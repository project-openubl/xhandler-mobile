import 'package:drift/drift.dart' show Value;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../amount_text.dart';
import '../../catalogs.dart';
import '../../data/database.dart';
import '../../strings.dart';
import '../../widgets/form_widgets.dart';
import '../../widgets/list_detail.dart';
import '../../widgets/search_list_page.dart';
import 'product_form_page.dart';
import 'product_repository.dart';

class ProductsPage extends StatelessWidget {
  const ProductsPage(this.company, {super.key});

  final Company company;

  @override
  Widget build(BuildContext context) => ListDetail(
    hint: Strings.chooseProduct,
    child: Builder(
      builder: (context) {
        final detail = ListDetail.of(context);
        void open([Product? product]) => detail.open(
          context,
          product?.id ?? ListDetail.newItem,
          ProductFormPage(company, product: product),
        );
        return SearchListPage(
          title: Strings.products,
          addTooltip: Strings.newProduct,
          onAdd: open,
          list: (search) => ProductList(
            company,
            search: search,
            onTap: open,
            selectedId: detail.selected,
          ),
        );
      },
    ),
  );
}

/// The company's products matching [search], favorites first
class ProductList extends ConsumerWidget {
  const ProductList(
    this.company, {
    super.key,
    required this.search,
    required this.onTap,
    this.showFavorite = true,
    this.controller,
    this.selectedId,
  });

  final Company company;
  final String search;
  final ValueChanged<Product> onTap;

  /// The product shown beside the list, if any
  final Object? selectedId;

  /// Star to mark favorites (the catalog page, not the pickers)
  final bool showFavorite;
  final ScrollController? controller;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final query = productsProvider((companyId: company.id, search: search));
    final products = ref.watch(query);
    return switch (products) {
      AsyncData(value: []) => const Center(child: Text(Strings.noResults)),
      AsyncData(:final value) => ListView(
        controller: controller,
        children: [
          for (final product in value)
            ListTile(
              title: Text(product.descripcion),
              subtitle: Text(
                '${formatMoney(company.moneda, product.precio)} · '
                '${Catalogs.unidadesMedida[product.unidadMedida] ?? product.unidadMedida}',
              ),
              trailing: showFavorite
                  ? IconButton(
                      tooltip: Strings.favorito,
                      icon: Icon(
                        product.favorito ? Icons.star : Icons.star_border,
                      ),
                      onPressed: () => ref
                          .read(productRepositoryProvider)
                          .update(
                            product.id,
                            ProductsCompanion(
                              favorito: Value(!product.favorito),
                            ),
                          ),
                    )
                  : null,
              selected: product.id == selectedId,
              onTap: () => onTap(product),
            ),
        ],
      ),
      AsyncError() => ErrorRetry(onRetry: () => ref.invalidate(query)),
      _ => const Center(child: CircularProgressIndicator()),
    };
  }
}
