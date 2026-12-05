import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../../../../core/database/hive_db.dart';
import '../../../../core/services/gemini_ai_service.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../domain/models/product_model.dart';
import '../../domain/models/category_model.dart';
import '../widgets/product_card.dart';

class SearchScreen extends StatefulWidget {
  final Function(ProductModel) onProductTap;

  const SearchScreen({super.key, required this.onProductTap});

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  final TextEditingController _searchController = TextEditingController();
  final FocusNode _focusNode = FocusNode();
  final ImagePicker _imagePicker = ImagePicker();

  List<ProductModel> _searchResults = [];
  List<ProductModel> _allProducts = [];
  final List<String> _recentSearches = [];
  bool _isSearching = false;
  String _selectedFilter = 'All';
  List<String> _filters = ['All'];
  List<CategoryModel> _categories = [];

  // Visual Search (Pinterest Lens style) state
  bool _isVisualMode = false;
  bool _isAnalyzingImage = false;
  Uint8List? _selectedImageBytes;
  String? _detectedItem;
  String? _detectedStyle;
  bool _isExactMatch = false;
  String? _availabilityMessage;
  String? _stylingTip;
  String? _visualError;

  @override
  void initState() {
    super.initState();
    final db = HiveDb.instance;
    _categories = db.getCategories();
    _filters = ['All', ..._categories.map((c) => c.name)];
    _allProducts = db.getActiveProducts();
    _searchResults = _allProducts;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      _focusNode.requestFocus();
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  void _onSearch(String query) {
    setState(() {
      _isVisualMode = false;
      _isSearching = query.isNotEmpty;
      _filterProducts(query);
    });
  }

  void _filterProducts(String query) {
    List<ProductModel> filtered = _allProducts;

    if (_selectedFilter != 'All') {
      filtered = filtered.where((p) => p.category == _selectedFilter).toList();
    }

    if (query.isNotEmpty) {
      final q = query.toLowerCase();
      filtered = filtered.where((p) {
        return p.name.toLowerCase().contains(q) ||
            p.category.toLowerCase().contains(q);
      }).toList();
    }

    _searchResults = filtered;
  }

  void _onFilterSelected(String filter) {
    setState(() {
      _selectedFilter = filter;
      _filterProducts(_searchController.text);
    });
  }

  void _addToRecentSearch(String query) {
    if (query.isEmpty) return;
    setState(() {
      _recentSearches.remove(query);
      _recentSearches.insert(0, query);
      if (_recentSearches.length > 5) {
        _recentSearches.removeLast();
      }
    });
  }

  void _onSearchSubmit(String query) {
    _addToRecentSearch(query);
    _focusNode.unfocus();
  }

  void _clearSearch() {
    _searchController.clear();
    setState(() {
      _isSearching = false;
      _isVisualMode = false;
      _selectedImageBytes = null;
      _selectedFilter = 'All';
      _searchResults = _allProducts;
    });
    _focusNode.requestFocus();
  }

  void _onPopularSearchTap(String query) {
    _searchController.text = query;
    _addToRecentSearch(query);
    _onSearch(query);
    _focusNode.unfocus();
  }

  Future<void> _openVisualSearchSheet() async {
    _focusNode.unfocus();
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      backgroundColor: AppColors.pureWhite,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: AppColors.borderGrey,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(height: 16),
              const Row(
                children: [
                  Icon(Icons.auto_awesome, color: AppColors.pitchBlack, size: 20),
                  SizedBox(width: 8),
                  Text(
                    'Cari Produk Lewat Foto (AI Lens)',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: AppColors.pitchBlack,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              const Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  'Foto atau upload gambar outfit referensi (jaket, kaos, hoodie, celana, dll). AI akan mencocokkannya dengan katalog toko kami.',
                  style: TextStyle(fontSize: 12.5, color: AppColors.softGrey),
                ),
              ),
              const SizedBox(height: 14),
              ListTile(
                leading: Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: AppColors.pitchBlack,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(
                    Icons.camera_alt_rounded,
                    color: AppColors.pureWhite,
                    size: 20,
                  ),
                ),
                title: const Text(
                  'Ambil Foto dengan Kamera',
                  style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
                ),
                subtitle: const Text(
                  'Foto langsung pakaian atau referensi gaya',
                  style: TextStyle(fontSize: 12),
                ),
                onTap: () => Navigator.pop(ctx, ImageSource.camera),
              ),
              ListTile(
                leading: Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: AppColors.lightGrey,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(
                    Icons.photo_library_rounded,
                    color: AppColors.pitchBlack,
                    size: 20,
                  ),
                ),
                title: const Text(
                  'Pilih Foto dari Galeri',
                  style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
                ),
                subtitle: const Text(
                  'Upload screenshot dari Pinterest / IG / TikTok',
                  style: TextStyle(fontSize: 12),
                ),
                onTap: () => Navigator.pop(ctx, ImageSource.gallery),
              ),
            ],
          ),
        ),
      ),
    );

    if (source == null) return;

    try {
      final picked = await _imagePicker.pickImage(
        source: source,
        maxWidth: 1024,
        maxHeight: 1024,
        imageQuality: 85,
      );
      if (picked == null) return;

      final bytes = await picked.readAsBytes();
      final isPng = picked.name.toLowerCase().endsWith('.png');
      await _analyzeVisualPhoto(bytes, mimeType: isPng ? 'image/png' : 'image/jpeg');
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Gagal mengambil foto: $e')),
        );
      }
    }
  }

  Future<void> _analyzeVisualPhoto(
    Uint8List bytes, {
    String mimeType = 'image/jpeg',
  }) async {
    setState(() {
      _isVisualMode = true;
      _isAnalyzingImage = true;
      _selectedImageBytes = bytes;
      _visualError = null;
      _searchResults = [];
    });

    try {
      final catalog = _allProducts
          .map(
            (p) => {
              'id': p.id,
              'name': p.name,
              'category': p.category,
              'price': p.price.toInt(),
              'description': p.description,
              'stock': p.stock,
            },
          )
          .toList();

      final prompt = '''
Kamu adalah AI Visual Search (seperti Pinterest Lens) untuk toko fashion streetwear & casual "Republik Casual".
Tugasmu:
1. Analisis gambar yang dikirim pengguna (bisa berupa foto jaket, kaos, hoodie, kemeja, celana, topi, sepatu, atau outfit lengkap).
2. Cocokkan item di gambar dengan katalog produk toko di bawah ini.

Katalog Produk Toko Republik Casual:
${jsonEncode(catalog)}

Aturan Wajib:
- Jika di katalog ada produk yang mirip / sejenis (misal user foto hoodie dan toko punya Hoodie, atau foto kaos dan toko punya T-Shirt), set "isExactMatchAvailable": true, dan masukkan ID produk yang cocok ke "matchedProductIds".
- Jika produk spesifik di foto TIDAK ADA di katalog toko (misal user foto jaket kulit/sepatu/celana jeans yang tidak dijual toko), set "isExactMatchAvailable": false, jelaskan dengan jujur & ramah di "availabilityMessage" bahwa item spesifik tersebut belum tersedia di Republik Casual, lalu tetap pilihkan 1-3 produk alternatif yang cocok dipadukan atau paling mendekati gayanya di "alternativeProductIds" (jika memang tidak ada sama sekali, kosongkan array).
- Tulis dalam bahasa Indonesia yang santai, jelas, dan TANPA simbol Markdown (** atau *).

Format JSON Output:
{
  "detectedItem": "Contoh: Jaket Bomber Hitam",
  "detectedStyle": "Contoh: Streetwear / Casual",
  "isExactMatchAvailable": false,
  "availabilityMessage": "Penjelasan jujur apakah produk persis ada di toko atau belum tersedia.",
  "stylingTip": "Tips singkat cara memadukan atau alternatif gaya dari item ini.",
  "matchedProductIds": ["prod_1"],
  "alternativeProductIds": ["prod_2", "prod_3"]
}
''';

      final result = await GeminiAiService.analyzeImageJson(
        imageBytes: bytes,
        prompt: prompt,
        mimeType: mimeType,
      );

      final productMap = {for (final p in _allProducts) p.id: p};
      final isExact = result['isExactMatchAvailable'] == true;
      final primaryIds = (result['matchedProductIds'] as List<dynamic>?) ?? [];
      final altIds = (result['alternativeProductIds'] as List<dynamic>?) ?? [];

      final pickedIds = isExact && primaryIds.isNotEmpty ? primaryIds : altIds;
      final matched = <ProductModel>[];
      for (final rawId in pickedIds) {
        final id = rawId.toString();
        if (productMap.containsKey(id) && !matched.any((p) => p.id == id)) {
          matched.add(productMap[id]!);
        }
      }

      if (!mounted) return;
      setState(() {
        _detectedItem = result['detectedItem']?.toString() ?? 'Item Fashion';
        _detectedStyle = result['detectedStyle']?.toString() ?? 'Casual';
        _isExactMatch = isExact && matched.isNotEmpty;
        _availabilityMessage = result['availabilityMessage']?.toString() ?? '';
        _stylingTip = result['stylingTip']?.toString() ?? '';
        _searchResults = matched;
        _isAnalyzingImage = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isAnalyzingImage = false;
        _visualError =
            'Gagal menganalisis foto. Pastikan koneksi internet lancar lalu coba lagi.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.offWhite,
      appBar: _buildAppBar(),
      body: Column(
        children: [
          if (!_isVisualMode) _buildFilterChips(),
          Expanded(
            child: _isVisualMode
                ? _buildVisualSearchBody()
                : (_isSearching
                    ? _buildSearchResults()
                    : _buildSearchSuggestions()),
          ),
        ],
      ),
    );
  }

  PreferredSizeWidget _buildAppBar() {
    return AppBar(
      backgroundColor: AppColors.pureWhite,
      elevation: 0,
      leading: IconButton(
        icon: const Icon(Icons.arrow_back_ios_new, size: 18),
        color: AppColors.pitchBlack,
        onPressed: () => Navigator.pop(context),
      ),
      title: _buildSearchField(),
      toolbarHeight: 60,
    );
  }

  Widget _buildSearchField() {
    return Container(
      height: 44,
      decoration: BoxDecoration(
        color: AppColors.lightGrey,
        borderRadius: BorderRadius.circular(12),
      ),
      child: TextField(
        controller: _searchController,
        focusNode: _focusNode,
        onChanged: _onSearch,
        onSubmitted: _onSearchSubmit,
        style: AppTextStyles.bodyMedium.copyWith(color: AppColors.pitchBlack),
        decoration: InputDecoration(
          hintText: 'Cari produk atau foto...',
          hintStyle: AppTextStyles.bodyMedium.copyWith(color: AppColors.softGrey),
          prefixIcon: const Icon(
            Icons.search_rounded,
            color: AppColors.softGrey,
            size: 20,
          ),
          suffixIcon: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (_searchController.text.isNotEmpty || _isVisualMode)
                GestureDetector(
                  onTap: _clearSearch,
                  child: Container(
                    margin: const EdgeInsets.only(right: 4),
                    padding: const EdgeInsets.all(4),
                    decoration: const BoxDecoration(
                      color: AppColors.softGrey,
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.close,
                      color: AppColors.pureWhite,
                      size: 12,
                    ),
                  ),
                ),
              IconButton(
                tooltip: 'Cari lewat Foto (AI Lens)',
                onPressed: _openVisualSearchSheet,
                icon: const Icon(
                  Icons.center_focus_strong_rounded,
                  color: AppColors.pitchBlack,
                  size: 20,
                ),
              ),
            ],
          ),
          border: InputBorder.none,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 12,
            vertical: 10,
          ),
        ),
      ),
    );
  }

  Widget _buildVisualSearchBody() {
    if (_isAnalyzingImage) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (_selectedImageBytes != null)
                ClipRRect(
                  borderRadius: BorderRadius.circular(14),
                  child: Image.memory(
                    _selectedImageBytes!,
                    width: 140,
                    height: 140,
                    fit: BoxFit.cover,
                  ),
                ),
              const SizedBox(height: 18),
              const CircularProgressIndicator(color: AppColors.pitchBlack),
              const SizedBox(height: 14),
              const Text(
                'AI sedang memindai foto referensi Anda...',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: AppColors.pitchBlack,
                ),
              ),
              const SizedBox(height: 4),
              const Text(
                'Mencocokkan model, warna, dan gaya dengan katalog toko',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 12, color: AppColors.softGrey),
              ),
            ],
          ),
        ),
      );
    }

    if (_visualError != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.error_outline, size: 48, color: AppColors.error),
              const SizedBox(height: 12),
              Text(
                _visualError!,
                textAlign: TextAlign.center,
                style: AppTextStyles.bodySmall,
              ),
              const SizedBox(height: 16),
              ElevatedButton(
                onPressed: _openVisualSearchSheet,
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.pitchBlack,
                  foregroundColor: AppColors.pureWhite,
                ),
                child: const Text('Coba Foto Lain'),
              ),
            ],
          ),
        ),
      );
    }

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Kartu Hasil Deteksi AI Lens
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppColors.pureWhite,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppColors.borderGrey),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (_selectedImageBytes != null)
                      ClipRRect(
                        borderRadius: BorderRadius.circular(10),
                        child: Image.memory(
                          _selectedImageBytes!,
                          width: 76,
                          height: 76,
                          fit: BoxFit.cover,
                        ),
                      ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: _isExactMatch
                                  ? const Color(0xFF16A34A).withValues(alpha: 0.12)
                                  : const Color(0xFFD97706).withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              _isExactMatch
                                  ? 'Produk Mirip Ditemukan'
                                  : 'Produk Persis Belum Tersedia',
                              style: TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w700,
                                color: _isExactMatch
                                    ? const Color(0xFF15803D)
                                    : const Color(0xFFB45309),
                              ),
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            _detectedItem ?? 'Item Terdeteksi',
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                              color: AppColors.pitchBlack,
                            ),
                          ),
                          if (_detectedStyle != null &&
                              _detectedStyle!.isNotEmpty)
                            Text(
                              'Gaya: $_detectedStyle',
                              style: AppTextStyles.caption,
                            ),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: 'Ganti Foto',
                      onPressed: _openVisualSearchSheet,
                      icon: const Icon(
                        Icons.camera_alt_outlined,
                        size: 20,
                        color: AppColors.pitchBlack,
                      ),
                    ),
                  ],
                ),
                if (_availabilityMessage != null &&
                    _availabilityMessage!.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Text(
                    _availabilityMessage!,
                    style: const TextStyle(
                      fontSize: 12.5,
                      color: AppColors.darkGrey,
                      height: 1.4,
                    ),
                  ),
                ],
                if (_stylingTip != null && _stylingTip!.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: AppColors.offWhite,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      'Tips Gaya: $_stylingTip',
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.darkGrey,
                        height: 1.35,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 16),
          if (_searchResults.isNotEmpty) ...[
            Text(
              _isExactMatch
                  ? 'Produk Paling Mirip di Toko (${_searchResults.length})'
                  : 'Alternatif Gaya yang Tersedia (${_searchResults.length})',
              style: AppTextStyles.labelLarge,
            ),
            const SizedBox(height: 10),
            GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                childAspectRatio: 0.6,
                crossAxisSpacing: 12,
                mainAxisSpacing: 12,
              ),
              itemCount: _searchResults.length,
              itemBuilder: (context, index) {
                final product = _searchResults[index];
                return ProductCard(
                  product: product,
                  onTap: () => widget.onProductTap(product),
                );
              },
            ),
          ] else ...[
            Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 24),
                child: Column(
                  children: [
                    const Icon(
                      Icons.inventory_2_outlined,
                      size: 40,
                      color: AppColors.softGrey,
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Belum ada produk yang cocok untuk foto ini',
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                        color: AppColors.darkGrey,
                      ),
                    ),
                    const SizedBox(height: 12),
                    OutlinedButton.icon(
                      onPressed: _clearSearch,
                      icon: const Icon(Icons.search),
                      label: const Text('Lihat Semua Produk'),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildFilterChips() {
    return Container(
      height: 48,
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        itemCount: _filters.length,
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (context, index) {
          final filter = _filters[index];
          final isSelected = filter == _selectedFilter;

          return GestureDetector(
            onTap: () => _onFilterSelected(filter),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
              decoration: BoxDecoration(
                color: isSelected ? AppColors.pitchBlack : AppColors.pureWhite,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: isSelected
                      ? AppColors.pitchBlack
                      : AppColors.borderGrey,
                  width: 1,
                ),
                boxShadow: isSelected
                    ? [
                        BoxShadow(
                          color: AppColors.pitchBlack.withValues(alpha: 0.1),
                          blurRadius: 6,
                          offset: const Offset(0, 2),
                        ),
                      ]
                    : null,
              ),
              child: Center(
                child: Text(
                  filter,
                  style: AppTextStyles.labelMedium.copyWith(
                    color: isSelected ? AppColors.pureWhite : AppColors.darkGrey,
                    fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildSearchSuggestions() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Banner Pinterest-style Visual Search
          GestureDetector(
            onTap: _openVisualSearchSheet,
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: AppColors.pureWhite,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: AppColors.borderGrey),
              ),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: AppColors.pitchBlack,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(
                      Icons.center_focus_strong_rounded,
                      color: AppColors.pureWhite,
                      size: 22,
                    ),
                  ),
                  const SizedBox(width: 12),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Cari Produk Lewat Foto (AI Lens)',
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w700,
                            color: AppColors.pitchBlack,
                          ),
                        ),
                        SizedBox(height: 2),
                        Text(
                          'Upload foto jaket atau outfit referensi, AI carikan yang mirip di toko',
                          style: TextStyle(
                            fontSize: 11.5,
                            color: AppColors.softGrey,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const Icon(
                    Icons.arrow_forward_ios_rounded,
                    size: 14,
                    color: AppColors.softGrey,
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 20),
          if (_recentSearches.isNotEmpty) ...[
            _buildSectionHeader(
              title: 'Pencarian Terakhir',
              actionText: 'Hapus',
              onAction: () => setState(() => _recentSearches.clear()),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: _recentSearches.map((search) {
                return _buildChip(
                  text: search,
                  icon: Icons.history_rounded,
                  isRecent: true,
                );
              }).toList(),
            ),
            const SizedBox(height: 24),
          ],
        ],
      ),
    );
  }

  Widget _buildSectionHeader({
    required String title,
    String? actionText,
    VoidCallback? onAction,
  }) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Row(
          children: [
            Container(
              width: 3,
              height: 14,
              decoration: BoxDecoration(
                gradient: AppColors.blackGradient,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(width: 8),
            Text(
              title,
              style: AppTextStyles.labelLarge,
            ),
          ],
        ),
        if (actionText != null)
          GestureDetector(
            onTap: onAction,
            child: Text(
              actionText,
              style: AppTextStyles.labelMedium,
            ),
          ),
      ],
    );
  }

  Widget _buildChip({
    required String text,
    required IconData icon,
    required bool isRecent,
  }) {
    return GestureDetector(
      onTap: () => _onPopularSearchTap(text),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: isRecent ? AppColors.lightGrey : AppColors.pureWhite,
          borderRadius: BorderRadius.circular(20),
          border: isRecent ? null : Border.all(color: AppColors.borderGrey),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 14, color: AppColors.softGrey),
            const SizedBox(width: 6),
            Text(
              text,
              style: AppTextStyles.caption.copyWith(color: AppColors.darkGrey),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSearchResults() {
    if (_searchResults.isEmpty) {
      return _buildEmptyState();
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: Text(
            'Ditemukan ${_searchResults.length} produk',
            style: AppTextStyles.caption,
          ),
        ),
        Expanded(
          child: GridView.builder(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              childAspectRatio: 0.6,
              crossAxisSpacing: 12,
              mainAxisSpacing: 12,
            ),
            itemCount: _searchResults.length,
            itemBuilder: (context, index) {
              final product = _searchResults[index];
              return ProductCard(
                product: product,
                onTap: () => widget.onProductTap(product),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 80,
              height: 80,
              decoration: BoxDecoration(
                color: AppColors.lightGrey,
                borderRadius: BorderRadius.circular(24),
              ),
              child: const Icon(
                Icons.search_off_rounded,
                size: 40,
                color: AppColors.softGrey,
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'Produk tidak ditemukan',
              style: AppTextStyles.heading4,
            ),
            const SizedBox(height: 8),
            Text(
              'Coba kata kunci lain atau gunakan AI Lens untuk cari lewat foto',
              style: AppTextStyles.bodySmall,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 16),
            GestureDetector(
              onTap: _clearSearch,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: AppColors.pitchBlack,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  'Hapus Filter',
                  style: AppTextStyles.labelMedium.copyWith(
                    fontWeight: FontWeight.w600,
                    color: AppColors.pureWhite,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
