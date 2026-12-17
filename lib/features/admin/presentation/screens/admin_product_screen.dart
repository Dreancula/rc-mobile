import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:rc_mobile_v2/core/database/hive_db.dart';
import 'package:rc_mobile_v2/core/services/supabase_service.dart';
import 'package:rc_mobile_v2/core/theme/app_colors.dart';
import 'package:rc_mobile_v2/core/widgets/product_image.dart';
import 'package:rc_mobile_v2/features/home/domain/models/product_model.dart';

class _PickedImage {
  final Uint8List bytes;
  final String name;
  const _PickedImage({required this.bytes, required this.name});
}

class AdminProductScreen extends StatefulWidget {
  final HiveDb db;
  const AdminProductScreen({super.key, required this.db});

  @override
  State<AdminProductScreen> createState() => _AdminProductScreenState();
}

class _AdminProductScreenState extends State<AdminProductScreen> {
  late HiveDb _db;
  String _filterCategory = 'Semua';
  String _searchQuery = '';
  Timer? _autoRefreshTimer;

  @override
  void initState() {
    super.initState();
    _db = widget.db;
    _sync();
    _autoRefreshTimer = Timer.periodic(const Duration(seconds: 10), (_) => _sync());
  }

  @override
  void dispose() {
    _autoRefreshTimer?.cancel();
    super.dispose();
  }

  Future<void> _sync() async {
    try {
      await SupabaseService.syncProductsFromRemote();
    } catch (_) {}
    if (mounted) setState(() {});
  }

  List<ProductModel> get _products {
    var list = _db.getProducts();
    if (_filterCategory != 'Semua') {
      list = list.where((p) => p.category == _filterCategory).toList();
    }
    if (_searchQuery.isNotEmpty) {
      list = list.where((p) => p.name.toLowerCase().contains(_searchQuery.toLowerCase())).toList();
    }
    list.sort((a, b) => a.name.compareTo(b.name));
    return list;
  }

  List<String> get _categories => ['Semua', ..._db.getCategories().map((c) => c.name)];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.offWhite,
      floatingActionButton: FloatingActionButton(
        onPressed: () => _showProductSheet(),
        backgroundColor: AppColors.pitchBlack,
        foregroundColor: AppColors.pureWhite,
        elevation: 4,
        child: const Icon(Icons.add),
      ),
      body: Column(
        children: [
          Container(
            color: AppColors.pureWhite,
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
            child: Column(
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(gradient: AppColors.softBlackGradient, borderRadius: BorderRadius.circular(10)),
                      child: const Icon(Icons.inventory_2_rounded, color: AppColors.pureWhite, size: 20),
                    ),
                    const SizedBox(width: 12),
                    const Text('Manajemen Produk', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: AppColors.pitchBlack)),
                    const Spacer(),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(color: AppColors.pitchBlack, borderRadius: BorderRadius.circular(20)),
                      child: Text('${_db.getProducts().length}', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.pureWhite)),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                TextField(
                  onChanged: (v) => setState(() => _searchQuery = v),
                  decoration: InputDecoration(
                    hintText: 'Cari produk...',
                    hintStyle: const TextStyle(fontSize: 14, color: AppColors.softGrey),
                    prefixIcon: const Icon(Icons.search_rounded, size: 20, color: AppColors.softGrey),
                    filled: true, fillColor: AppColors.lightGrey,
                    contentPadding: const EdgeInsets.symmetric(vertical: 12),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
                  ),
                ),
                const SizedBox(height: 10),
                SizedBox(
                  height: 34,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    children: _categories.map((cat) {
                      final isSelected = cat == _filterCategory;
                      return Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: GestureDetector(
                          onTap: () => setState(() => _filterCategory = cat),
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 14),
                            decoration: BoxDecoration(
                              gradient: isSelected ? AppColors.blackGradient : null,
                              color: isSelected ? null : AppColors.lightGrey,
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Center(child: Text(cat, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: isSelected ? AppColors.pureWhite : AppColors.softGrey))),
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: _products.isEmpty
                ? Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.inventory_2_outlined, size: 48, color: AppColors.softGrey),
                        const SizedBox(height: 12),
                        const Text('Belum ada produk', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: AppColors.pitchBlack)),
                      ],
                    ),
                  )
                : RefreshIndicator(
                    color: AppColors.pitchBlack,
                    onRefresh: _sync,
                    child: ListView.builder(
                      padding: const EdgeInsets.all(16),
                      itemCount: _products.length,
                      itemBuilder: (context, index) => _buildProductCard(_products[index]),
                    ),
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildProductCard(ProductModel product) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: AppColors.pureWhite,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.borderGrey.withValues(alpha: 0.5)),
        boxShadow: [BoxShadow(color: AppColors.pitchBlack.withValues(alpha: 0.04), blurRadius: 8, offset: const Offset(0, 2))],
      ),
      child: InkWell(
        onTap: () => _showProductSheet(product: product),
        borderRadius: BorderRadius.circular(14),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              Container(
                width: 60, height: 60,
                decoration: BoxDecoration(color: AppColors.lightGrey, borderRadius: BorderRadius.circular(12)),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: ProductImage(imageUrl: product.imageUrl, width: 60, height: 60),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(product.name, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: AppColors.pitchBlack), maxLines: 1, overflow: TextOverflow.ellipsis),
                    const SizedBox(height: 4),
                    Text('Rp ${_f(product.price)}', style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: AppColors.pitchBlack)),
                    const SizedBox(height: 2),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                      decoration: BoxDecoration(color: AppColors.lightGrey, borderRadius: BorderRadius.circular(4)),
                      child: Text(product.category, style: const TextStyle(fontSize: 10, color: AppColors.softGrey)),
                    ),
                  ],
                ),
              ),
              Column(
                children: [
                  Switch(
                    value: product.isActive,
                    onChanged: (_) async {
                      await _db.toggleProductActive(product.id);
                      await SupabaseService.upsertProduct(
                        _db.getProductById(product.id) ?? product.copyWith(isActive: !product.isActive),
                      );
                      if (mounted) setState(() {});
                    },
                    activeTrackColor: AppColors.pitchBlack,
                    inactiveThumbColor: AppColors.softGrey,
                  ),
                  Text(product.isActive ? 'Aktif' : 'Nonaktif', style: TextStyle(fontSize: 9, color: product.isActive ? AppColors.success : AppColors.softGrey)),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showProductSheet({ProductModel? product}) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => _ProductFormSheet(db: _db, product: product, onSaved: () => setState(() {})),
    );
  }

  String _f(double n) => n.toStringAsFixed(0).replaceAllMapped(RegExp(r'(\d)(?=(\d{3})+(?!\d))'), (m) => '${m[1]}.');
}

class _ProductFormSheet extends StatefulWidget {
  final HiveDb db;
  final ProductModel? product;
  final VoidCallback onSaved;
  const _ProductFormSheet({required this.db, this.product, required this.onSaved});

  @override
  State<_ProductFormSheet> createState() => _ProductFormSheetState();
}

class _ProductFormSheetState extends State<_ProductFormSheet> {
  late HiveDb _db;
  final _formKey = GlobalKey<FormState>();
  late TextEditingController _nameCtrl, _priceCtrl, _descCtrl, _weightCtrl;
  late List<TextEditingController> _sizeStockCtrls;
  late List<String> _sizeLabels;
  late String _category;
  late List<String> _images; // existing URLs/assets (or legacy local paths)
  final List<_PickedImage> _newImages = []; // newly picked images (web+mobile safe)
  bool _isSaving = false;

  bool get _isEditing => widget.product != null;
  int get _totalImageCount => _images.length + _newImages.length;

  @override
  void initState() {
    super.initState();
    _db = widget.db;
    final p = widget.product;
    _nameCtrl = TextEditingController(text: p?.name ?? '');
    _priceCtrl = TextEditingController(text: p != null ? p.price.toStringAsFixed(0) : '');
    _descCtrl = TextEditingController(text: p?.description ?? '');
    _weightCtrl = TextEditingController(text: p != null ? p.weight.toStringAsFixed(0) : '');
    _category = p?.category ?? '';
    _images = p?.images.toList() ?? [];
    _sizeLabels = p?.availableSizes.toList() ?? ['S', 'M', 'L', 'XL'];
    _sizeStockCtrls = _sizeLabels.map((s) => TextEditingController(
      text: p != null ? p.stockForSize(s).toString() : '50',
    )).toList();
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _priceCtrl.dispose();
    _descCtrl.dispose();
    _weightCtrl.dispose();
    for (final c in _sizeStockCtrls) { c.dispose(); }
    super.dispose();
  }

  Future<void> _pickImage() async {
    if (_totalImageCount >= 5) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Maksimal 5 foto'),
          backgroundColor: AppColors.softGrey,
        ));
      }
      return;
    }
    try {
      if (!mounted) return;
      final picked = await ImagePicker().pickImage(source: ImageSource.gallery, imageQuality: 85);
      if (picked != null && mounted) {
        final bytes = await picked.readAsBytes();
        setState(() => _newImages.add(_PickedImage(bytes: bytes, name: picked.name)));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text('Gagal membuka galeri: $e'),
          backgroundColor: AppColors.error,
        ));
      }
    }
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    if (_category.isEmpty) { ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Pilih kategori'))); return; }
    setState(() => _isSaving = true);

    try {
      final stockPerSize = <String, int>{};
      for (int i = 0; i < _sizeLabels.length; i++) {
        stockPerSize[_sizeLabels[i]] = int.parse(_sizeStockCtrls[i].text.trim());
      }

      // Upload images to Supabase Storage so other devices can see them.
      final resolvedImages = <String>[];
      var uploadFailed = false;

      // Existing images (remote URLs / assets / legacy local paths)
      for (final img in _images) {
        final isRemote = img.startsWith('http://') || img.startsWith('https://');
        final isAsset = img.startsWith('assets/');
        if (isRemote || isAsset) {
          resolvedImages.add(img);
          continue;
        }
        // Legacy local path (can't be read on web). Keep as-is; admin should re-pick.
        uploadFailed = true;
        resolvedImages.add(img);
      }

      // Newly picked images (bytes) - cross-platform upload
      for (final picked in _newImages) {
        final uploaded = await SupabaseService.uploadProductImageBytes(
          picked.bytes,
          fileNameHint: picked.name,
        );
        if (uploaded == null) {
          uploadFailed = true;
        } else {
          resolvedImages.add(uploaded);
        }
      }

      final product = ProductModel(
        id: _isEditing ? widget.product!.id : DateTime.now().millisecondsSinceEpoch.toString(),
        name: _nameCtrl.text.trim(),
        price: double.parse(_priceCtrl.text.trim()),
        images: resolvedImages,
        category: _category,
        description: _descCtrl.text.trim(),
        stockPerSize: stockPerSize,
        availableSizes: List.from(_sizeLabels),
        weight: double.parse(_weightCtrl.text.trim()),
        isActive: widget.product?.isActive ?? true,
      );
      await _db.saveProduct(product);
      // Best-effort immediate sync confirmation (saveProduct already upserts).
      await SupabaseService.upsertProduct(product);
      widget.onSaved();
      if (mounted) {
        if (uploadFailed) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Produk tersimpan, tapi sebagian foto gagal upload ke server. Cek bucket Supabase "product-images".'),
              backgroundColor: AppColors.error,
            ),
          );
        }
        Navigator.pop(context);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Gagal menyimpan produk: $e'), backgroundColor: AppColors.error),
        );
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.of(context).viewInsets.bottom;
    return Container(
      height: MediaQuery.of(context).size.height * 0.9,
      decoration: const BoxDecoration(color: AppColors.pureWhite, borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      child: Column(
        children: [
          Center(child: Container(margin: const EdgeInsets.only(top: 12), width: 40, height: 4, decoration: BoxDecoration(color: AppColors.borderGrey, borderRadius: BorderRadius.circular(2)))),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(_isEditing ? 'Edit Produk' : 'Tambah Produk', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: AppColors.pitchBlack, letterSpacing: -0.3)),
                GestureDetector(
                  onTap: () => Navigator.pop(context),
                  child: Container(padding: const EdgeInsets.all(8), decoration: BoxDecoration(color: AppColors.lightGrey, shape: BoxShape.circle), child: const Icon(Icons.close, size: 20, color: AppColors.pitchBlack)),
                ),
              ],
            ),
          ),
          const Divider(height: 1, color: AppColors.borderGrey),
          Expanded(
            child: SingleChildScrollView(
              padding: EdgeInsets.fromLTRB(16, 16, 16, bottom + 16),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildImagePicker(),
                    const SizedBox(height: 20),
                    _field('Nama Produk'),
                    const SizedBox(height: 8),
                    TextFormField(controller: _nameCtrl, decoration: _inputDec(), validator: (v) => v == null || v.trim().isEmpty ? 'Wajib diisi' : null),
                    const SizedBox(height: 16),
                    _field('Harga'),
                    const SizedBox(height: 8),
                    TextFormField(controller: _priceCtrl, keyboardType: TextInputType.number, decoration: _inputDec('Rp'),
                      validator: (v) { if (v == null || v.trim().isEmpty) return 'Wajib diisi'; final p = double.tryParse(v.trim()); if (p == null || p <= 0) return 'Tidak valid'; return null; }),
                    const SizedBox(height: 16),
                    _field('Kategori'),
                    const SizedBox(height: 8),
                    DropdownButtonFormField<String>(
                      initialValue: _category.isNotEmpty ? _category : null,
                      items: _db.getCategories().map((c) => DropdownMenuItem(value: c.name, child: Text(c.name))).toList(),
                      onChanged: (v) { if (v != null) setState(() => _category = v); },
                      decoration: _inputDec('Pilih'),
                      validator: (v) => v == null || v.isEmpty ? 'Wajib pilih' : null,
                    ),
                    _field('Stok per Ukuran'),
                    const SizedBox(height: 8),
                    ...List.generate(_sizeLabels.length, (i) {
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Row(
                          children: [
                            Container(
                              width: 48,
                              padding: const EdgeInsets.symmetric(vertical: 12),
                              decoration: BoxDecoration(color: AppColors.pitchBlack, borderRadius: BorderRadius.circular(8)),
                              child: Text(_sizeLabels[i], textAlign: TextAlign.center, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: AppColors.pureWhite)),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: TextFormField(
                                controller: _sizeStockCtrls[i],
                                keyboardType: TextInputType.number,
                                decoration: _inputDec('Stok ukuran ${_sizeLabels[i]}'),
                                validator: (v) { if (v == null || v.trim().isEmpty) return 'Wajib diisi'; final s = int.tryParse(v.trim()); if (s == null || s < 0) return 'Tidak valid'; return null; },
                              ),
                            ),
                          ],
                        ),
                      );
                    }),
                    const SizedBox(height: 16),
                    _field('Berat (gram)'),
                    const SizedBox(height: 8),
                    TextFormField(controller: _weightCtrl, keyboardType: TextInputType.number, decoration: _inputDec('Contoh: 250'),
                      validator: (v) { if (v == null || v.trim().isEmpty) return 'Wajib diisi'; final w = double.tryParse(v.trim()); if (w == null || w <= 0) return 'Tidak valid'; return null; }),
                    const SizedBox(height: 16),
                    _field('Deskripsi'),
                    const SizedBox(height: 8),
                    TextFormField(controller: _descCtrl, maxLines: 4, decoration: _inputDec('Deskripsi produk')),
                    const SizedBox(height: 24),
                    SizedBox(
                      width: double.infinity, height: 50,
                      child: ElevatedButton(
                        onPressed: _isSaving ? null : _save,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.pitchBlack, foregroundColor: AppColors.pureWhite,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                          elevation: 4, shadowColor: AppColors.pitchBlack.withValues(alpha: 0.3),
                        ),
                        child: _isSaving
                            ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.5, color: AppColors.pureWhite))
                            : Text(_isEditing ? 'Simpan Perubahan' : 'Tambah Produk', style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
                      ),
                    ),
                    if (_isEditing) ...[
                      const SizedBox(height: 12),
                      SizedBox(
                        width: double.infinity, height: 50,
                        child: OutlinedButton(
                          onPressed: () async {
                            await _db.deleteProduct(widget.product!.id);
                            await SupabaseService.deleteProduct(widget.product!.id);
                            widget.onSaved();
                            if (context.mounted) Navigator.pop(context);
                          },
                          style: OutlinedButton.styleFrom(foregroundColor: AppColors.error, side: const BorderSide(color: AppColors.error), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))),
                          child: const Text('Hapus Produk', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
                        ),
                      ),
                    ],
                    const SizedBox(height: 32),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _field(String label) => Text(label, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w500, color: AppColors.pitchBlack));

  InputDecoration _inputDec([String? hint]) => InputDecoration(
    hintText: hint, hintStyle: const TextStyle(fontSize: 14, color: AppColors.softGrey),
    filled: true, fillColor: AppColors.lightGrey,
    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
  );

  Widget _buildImagePicker() {
    final crossAxisCount = 3;
    final itemCount = (_totalImageCount < 5 ? _totalImageCount + 1 : _totalImageCount);
    return GridView(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: crossAxisCount,
        crossAxisSpacing: 8,
        mainAxisSpacing: 8,
        childAspectRatio: 1,
      ),
      children: List.generate(itemCount, (index) {
        if (index < _totalImageCount) {
          final isExisting = index < _images.length;
          final imgPath = isExisting ? _images[index] : null;
          final picked = !isExisting ? _newImages[index - _images.length] : null;
          return Stack(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: picked != null
                    ? Image.memory(picked.bytes, fit: BoxFit.cover, width: double.infinity, height: double.infinity)
                    : ProductImage(imageUrl: imgPath ?? '', fit: BoxFit.cover, width: double.infinity, height: double.infinity),
              ),
              Positioned(
                top: 4, right: 4,
                child: GestureDetector(
                  onTap: () => setState(() {
                    if (isExisting) {
                      _images.removeAt(index);
                    } else {
                      _newImages.removeAt(index - _images.length);
                    }
                  }),
                  child: Container(
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(color: AppColors.pitchBlack.withValues(alpha: 0.6), shape: BoxShape.circle),
                    child: const Icon(Icons.close, size: 14, color: AppColors.pureWhite),
                  ),
                ),
              ),
              if (index == 0)
                Positioned(
                  bottom: 4, left: 4,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(color: AppColors.pitchBlack.withValues(alpha: 0.6), borderRadius: BorderRadius.circular(8)),
                    child: const Text('Utama', style: TextStyle(fontSize: 9, color: AppColors.pureWhite)),
                  ),
                ),
            ],
          );
        }
        return GestureDetector(
          onTap: _pickImage,
          child: Container(
            decoration: BoxDecoration(
              color: AppColors.lightGrey,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppColors.borderGrey),
            ),
            child: const Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.add_photo_alternate_outlined, size: 28, color: AppColors.softGrey),
                SizedBox(height: 4),
                Text('Tambah', style: TextStyle(fontSize: 11, color: AppColors.softGrey)),
              ],
            ),
          ),
        );
      }),
    );
  }
}
