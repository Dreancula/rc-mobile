import 'dart:convert';
import 'package:flutter/material.dart';
import '../../../../core/database/hive_db.dart';
import '../../../../core/services/gemini_ai_service.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/widgets/product_image.dart';
import '../../domain/models/product_model.dart';
import '../../data/repositories/cart_repository.dart';

class AiStylistScreen extends StatefulWidget {
  const AiStylistScreen({super.key});

  @override
  State<AiStylistScreen> createState() => _AiStylistScreenState();
}

class _AiStylistScreenState extends State<AiStylistScreen> {
  String? _selectedGender;
  final _heightCtrl = TextEditingController();
  final _weightCtrl = TextEditingController();
  final _budgetCtrl = TextEditingController();
  final _occasionCtrl = TextEditingController();

  String? _selectedStyle;
  String _selectedFit = 'Regular';

  List<ProductModel> _recommendations = [];
  Map<String, String> _itemReasons = {};
  String _recommendedSize = '';
  String _sizeReason = '';
  String _stylingSummary = '';
  bool _isAiPowered = true;
  bool _isLoading = false;
  bool _showResults = false;
  bool _showAdvancedOptions = false;

  static const _styleCategories = {
    'Casual': ['T-Shirt', 'Hoodie', 'Celana', 'Jaket', 'Topi'],
    'Formal': ['Kemeja', 'Celana'],
    'Sporty': ['T-Shirt', 'Jaket', 'Hoodie', 'Topi'],
    'Streetwear': ['T-Shirt', 'Jaket', 'Hoodie', 'Celana', 'Topi'],
  };

  static const Map<String, IconData> _styleIcons = {
    'Casual': Icons.checkroom_rounded,
    'Formal': Icons.dry_cleaning_rounded,
    'Sporty': Icons.sports_baseball_rounded,
    'Streetwear': Icons.shopping_bag_rounded,
  };

  static const Map<String, IconData> _genderIcons = {
    'Pria': Icons.man_rounded,
    'Wanita': Icons.woman_rounded,
  };

  static const List<String> _fitOptions = ['Slim Fit', 'Regular', 'Oversize'];

  String _fallbackSizeForWeight(double weight, double? height) {
    String base;
    if (weight < 52) {
      base = 'S';
    } else if (weight < 63) {
      base = 'M';
    } else if (weight < 76) {
      base = 'L';
    } else {
      base = 'XL';
    }
    if (height != null && height >= 178 && base == 'M') base = 'L';
    if (_selectedFit == 'Oversize') {
      if (base == 'S') return 'M';
      if (base == 'M') return 'L';
      if (base == 'L') return 'XL';
    }
    return base;
  }

  Future<void> _recommend() async {
    final weight = double.tryParse(_weightCtrl.text.trim());
    final height = double.tryParse(_heightCtrl.text.trim());
    final budget = double.tryParse(
      _budgetCtrl.text.replaceAll(RegExp(r'[^0-9]'), ''),
    );
    final occasion = _occasionCtrl.text.trim();

    if (_selectedGender == null || weight == null || _selectedStyle == null) {
      _showToast('Lengkapi jenis kelamin, berat badan, dan gaya');
      return;
    }

    FocusScope.of(context).unfocus();
    setState(() {
      _isLoading = true;
      _showResults = false;
    });

    final allProducts = HiveDb.instance
        .getActiveProducts()
        .where((p) => p.stock > 0)
        .toList();

    if (allProducts.isEmpty) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _recommendations = [];
        _showResults = true;
      });
      return;
    }

    try {
      final catalogJson = allProducts
          .map(
            (p) => {
              'id': p.id,
              'name': p.name,
              'category': p.category,
              'price': p.price.toInt(),
              'sizes': p.availableSizes,
              'stockPerSize': p.stockPerSize,
              'description': p.description,
            },
          )
          .toList();

      final prompt = '''
Kamu adalah fashion stylist profesional untuk toko streetwear & casual "Republik Casual".
Tugasmu: pilihkan kombinasi outfit Mix & Match terbaik HANYA dari katalog produk yang tersedia di bawah ini.

Profil Pembeli:
- Jenis Kelamin: $_selectedGender
- Tinggi Badan: ${height != null ? '${height.toInt()} cm' : 'Tidak disebutkan'}
- Berat Badan: ${weight.toInt()} kg
- Preferensi Fit: $_selectedFit
- Gaya Utama: $_selectedStyle
- Budget Maksimal: ${budget != null ? 'Rp ${budget.toInt()}' : 'Fleksibel'}
- Acara / Kebutuhan: ${occasion.isNotEmpty ? occasion : 'Pemakaian harian / santai'}

Katalog Produk Tersedia (Stok > 0):
${jsonEncode(catalogJson)}

Aturan Wajib:
1. Pilih 2 hingga 4 produk yang saling melengkapi (misal atasan + bawahan + aksesoris) yang masih memiliki stok dan sesuai budget (jika budget disebutkan, usahakan total harga <= budget atau paling mendekati).
2. Gunakan `productId` persis seperti di katalog. Jangan pernah mengarang produk yang tidak ada di katalog.
3. Berikan `recommendedSize` ("S", "M", "L", atau "XL") berdasarkan tinggi, berat badan, dan preferensi fit ($_selectedFit).
4. Jawab dalam bahasa Indonesia yang santai, ramah, dan meyakinkan.

Format JSON Output:
{
  "recommendedSize": "L",
  "sizeReason": "Penjelasan singkat kenapa ukuran ini pas untuk postur & preferensi fit pembeli.",
  "stylingSummary": "Ringkasan gaya outfit hasil racikan AI untuk acara pembeli (2-3 kalimat).",
  "outfitItems": [
    {
      "productId": "prod_1",
      "reason": "Alasan singkat kenapa item ini cocok dipadukan."
    }
  ]
}
''';

      final result = await GeminiAiService.generateJson(
        prompt: prompt,
        temperature: 0.4,
      );

      final recSize =
          (result['recommendedSize']?.toString().trim().toUpperCase() ?? '');
      final validSize = ['S', 'M', 'L', 'XL'].contains(recSize)
          ? recSize
          : _fallbackSizeForWeight(weight, height);

      final rawItems = (result['outfitItems'] as List<dynamic>?) ?? [];
      final matched = <ProductModel>[];
      final reasons = <String, String>{};
      final productMap = {for (final p in allProducts) p.id: p};

      for (final item in rawItems) {
        if (item is Map<String, dynamic>) {
          final id = item['productId']?.toString();
          final reason = item['reason']?.toString() ?? '';
          if (id != null &&
              productMap.containsKey(id) &&
              !matched.any((p) => p.id == id)) {
            matched.add(productMap[id]!);
            if (reason.isNotEmpty) reasons[id] = reason;
          }
        }
      }

      if (matched.isEmpty) {
        throw Exception('AI tidak menemukan kombinasi produk yang cocok');
      }

      if (!mounted) return;
      setState(() {
        _recommendedSize = validSize;
        _sizeReason = result['sizeReason']?.toString() ??
            'Ukuran disesuaikan dengan berat & tinggi badan kamu.';
        _stylingSummary = result['stylingSummary']?.toString() ??
            'Kombinasi outfit pilihan AI untuk gaya $_selectedStyle.';
        _recommendations = matched;
        _itemReasons = reasons;
        _isAiPowered = true;
        _isLoading = false;
        _showResults = true;
      });
    } catch (_) {
      // Fallback ke rekomendasi lokal jika offline / API error
      final categories = _styleCategories[_selectedStyle] ?? [];
      var matched = allProducts
          .where((p) => categories.contains(p.category))
          .toList();
      if (budget != null && budget > 0) {
        matched = matched.where((p) => p.price <= budget).toList();
      }
      final fallbackSize = _fallbackSizeForWeight(weight, height);

      if (!mounted) return;
      setState(() {
        _recommendedSize = fallbackSize;
        _sizeReason =
            'Estimasi ukuran berdasarkan berat ${weight.toInt()} kg & fit $_selectedFit.';
        _stylingSummary =
            'Rekomendasi produk $_selectedStyle pilihan toko (mode offline).';
        _recommendations = matched.take(4).toList();
        _itemReasons = {};
        _isAiPowered = false;
        _isLoading = false;
        _showResults = true;
      });
    }
  }

  void _showToast(String message, {bool isError = false}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: isError ? AppColors.error : AppColors.pitchBlack,
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 2),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
    );
  }

  String _formatPrice(double price) => CartRepository.formatPrice(price);

  double get _totalPrice =>
      _recommendations.fold(0.0, (sum, p) => sum + p.price);

  void _addToCart(ProductModel product) {
    if (product.stock <= 0) {
      _showToast('Stok ${product.name} habis', isError: true);
      return;
    }
    final size = product.availableSizes.contains(_recommendedSize)
        ? _recommendedSize
        : product.availableSizes.first;
    try {
      CartRepository().addItem(product: product, selectedSize: size);
      _showToast('${product.name} ($size) ditambahkan ke keranjang');
    } catch (e) {
      _showToast(e.toString(), isError: true);
    }
  }

  void _addAllToCart() {
    int added = 0;
    for (final product in _recommendations) {
      if (product.stock <= 0) continue;
      final size = product.availableSizes.contains(_recommendedSize)
          ? _recommendedSize
          : product.availableSizes.first;
      try {
        CartRepository().addItem(product: product, selectedSize: size);
        added++;
      } catch (_) {}
    }
    if (added > 0) {
      _showToast('$added produk ditambahkan ke keranjang');
    } else {
      _showToast('Tidak ada produk yang bisa ditambahkan', isError: true);
    }
  }

  @override
  void dispose() {
    _heightCtrl.dispose();
    _weightCtrl.dispose();
    _budgetCtrl.dispose();
    _occasionCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.offWhite,
      appBar: _buildAppBar(),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildGenderSection(),
            const SizedBox(height: 16),
            _buildWeightSection(),
            const SizedBox(height: 16),
            _buildStyleSection(),
            const SizedBox(height: 14),
            _buildAdvancedToggle(),
            if (_showAdvancedOptions) ...[
              const SizedBox(height: 14),
              _buildAdvancedSection(),
            ],
            const SizedBox(height: 20),
            _buildRecommendButton(),
            if (_showResults) ...[
              const SizedBox(height: 24),
              _buildResultsHeader(),
              const SizedBox(height: 12),
              if (_recommendations.isEmpty)
                _buildEmptyState()
              else ...[
                _buildAiSummaryCard(),
                const SizedBox(height: 12),
                ..._recommendations.map(
                  (product) => _buildProductCard(product),
                ),
                const SizedBox(height: 12),
                _buildTotalPrice(),
                const SizedBox(height: 10),
                _buildAddAllButton(),
              ],
            ],
            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }

  PreferredSizeWidget _buildAppBar() {
    return AppBar(
      backgroundColor: AppColors.pureWhite,
      elevation: 0,
      title: Row(
        children: [
          Container(
            width: 4,
            height: 24,
            decoration: BoxDecoration(
              gradient: AppColors.blackGradient,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const SizedBox(width: 10),
          const Text(
            'AI Stylist',
            style: AppTextStyles.heading3,
          ),
          const Spacer(),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: AppColors.pitchBlack,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.auto_awesome,
                  color: AppColors.pureWhite,
                  size: 12,
                ),
                const SizedBox(width: 4),
                Text(
                  'Gemini AI',
                  style: AppTextStyles.labelSmall.copyWith(
                    color: AppColors.pureWhite,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
      centerTitle: false,
    );
  }

  Widget _buildGenderSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Jenis Kelamin',
          style: AppTextStyles.labelMedium.copyWith(
            color: AppColors.pitchBlack,
          ),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            _genderChip('Pria'),
            const SizedBox(width: 10),
            _genderChip('Wanita'),
          ],
        ),
      ],
    );
  }

  Widget _genderChip(String label) {
    final selected = _selectedGender == label;
    return Expanded(
      child: GestureDetector(
        onTap: () => setState(() => _selectedGender = label),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 12),
          decoration: BoxDecoration(
            color: selected ? AppColors.pitchBlack : AppColors.pureWhite,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: selected ? AppColors.pitchBlack : AppColors.borderGrey,
              width: selected ? 2 : 1,
            ),
            boxShadow: selected
                ? [
                    BoxShadow(
                      color: AppColors.pitchBlack.withValues(alpha: 0.08),
                      blurRadius: 8,
                      offset: const Offset(0, 2),
                    ),
                  ]
                : null,
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                _genderIcons[label]!,
                color: selected ? AppColors.pureWhite : AppColors.darkGrey,
                size: 20,
              ),
              const SizedBox(width: 8),
              Text(
                label,
                style: AppTextStyles.labelMedium.copyWith(
                  color: selected ? AppColors.pureWhite : AppColors.darkGrey,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildWeightSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Berat Badan (kg)',
          style: AppTextStyles.labelMedium.copyWith(
            color: AppColors.pitchBlack,
          ),
        ),
        const SizedBox(height: 8),
        _inputBox(
          controller: _weightCtrl,
          hint: 'Masukkan berat badan (misal: 65)',
          icon: Icons.fitness_center_rounded,
          keyboardType: TextInputType.number,
          onChanged: (_) => setState(() {}),
        ),
      ],
    );
  }

  Widget _buildAdvancedToggle() {
    return GestureDetector(
      onTap: () => setState(() => _showAdvancedOptions = !_showAdvancedOptions),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            _showAdvancedOptions
                ? Icons.keyboard_arrow_up_rounded
                : Icons.tune_rounded,
            size: 16,
            color: AppColors.softGrey,
          ),
          const SizedBox(width: 6),
          Text(
            _showAdvancedOptions
                ? 'Sembunyikan opsi tambahan'
                : 'Opsi tambahan (Tinggi, Fit, Budget, Acara)',
            style: AppTextStyles.caption.copyWith(
              color: AppColors.darkGrey,
              fontWeight: FontWeight.w600,
              decoration: TextDecoration.underline,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAdvancedSection() {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.pureWhite,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.borderGrey),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Tinggi (cm)',
                      style: AppTextStyles.caption.copyWith(
                        color: AppColors.pitchBlack,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 6),
                    _inputBox(
                      controller: _heightCtrl,
                      hint: '172',
                      icon: Icons.height_rounded,
                      keyboardType: TextInputType.number,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Budget Maks (Rp)',
                      style: AppTextStyles.caption.copyWith(
                        color: AppColors.pitchBlack,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 6),
                    _inputBox(
                      controller: _budgetCtrl,
                      hint: '350000',
                      icon: Icons.payments_outlined,
                      keyboardType: TextInputType.number,
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          _buildFitSection(),
          const SizedBox(height: 12),
          Text(
            'Acara / Kebutuhan',
            style: AppTextStyles.caption.copyWith(
              color: AppColors.pitchBlack,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 6),
          _inputBox(
            controller: _occasionCtrl,
            hint: 'Misal: Nongkrong malam di kafe',
            icon: Icons.edit_note_rounded,
          ),
        ],
      ),
    );
  }

  Widget _inputBox({
    required TextEditingController controller,
    required String hint,
    required IconData icon,
    TextInputType keyboardType = TextInputType.text,
    int maxLines = 1,
    ValueChanged<String>? onChanged,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.pureWhite,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.borderGrey),
      ),
      child: TextField(
        controller: controller,
        keyboardType: keyboardType,
        maxLines: maxLines,
        onChanged: onChanged,
        style: AppTextStyles.priceTextSmall,
        decoration: InputDecoration(
          hintText: hint,
          hintStyle: AppTextStyles.caption.copyWith(fontSize: 13),
          prefixIcon: Icon(
            icon,
            size: 18,
            color: AppColors.softGrey,
          ),
          border: InputBorder.none,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 14,
            vertical: 12,
          ),
        ),
      ),
    );
  }

  Widget _buildFitSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Preferensi Fit',
          style: AppTextStyles.labelMedium.copyWith(
            color: AppColors.pitchBlack,
          ),
        ),
        const SizedBox(height: 8),
        Row(
          children: _fitOptions.map((fit) {
            final selected = _selectedFit == fit;
            return Expanded(
              child: GestureDetector(
                onTap: () => setState(() => _selectedFit = fit),
                child: Container(
                  margin: EdgeInsets.only(
                    right: fit != _fitOptions.last ? 8 : 0,
                  ),
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  decoration: BoxDecoration(
                    color: selected ? AppColors.pitchBlack : AppColors.pureWhite,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color:
                          selected ? AppColors.pitchBlack : AppColors.borderGrey,
                      width: selected ? 2 : 1,
                    ),
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    fit,
                    style: AppTextStyles.caption.copyWith(
                      fontWeight: FontWeight.w600,
                      color:
                          selected ? AppColors.pureWhite : AppColors.darkGrey,
                    ),
                  ),
                ),
              ),
            );
          }).toList(),
        ),
      ],
    );
  }

  Widget _buildStyleSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Pilih Gaya',
          style: AppTextStyles.labelMedium.copyWith(
            color: AppColors.pitchBlack,
          ),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: _styleCategories.keys.map((style) {
            final selected = _selectedStyle == style;
            return GestureDetector(
              onTap: () => setState(() {
                _selectedStyle = selected ? null : style;
              }),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: selected ? AppColors.pitchBlack : AppColors.pureWhite,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: selected
                        ? AppColors.pitchBlack
                        : AppColors.borderGrey,
                    width: selected ? 2 : 1,
                  ),
                  boxShadow: selected
                      ? [
                          BoxShadow(
                            color: AppColors.pitchBlack.withValues(alpha: 0.08),
                            blurRadius: 6,
                            offset: const Offset(0, 2),
                          ),
                        ]
                      : null,
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      _styleIcons[style]!,
                      size: 16,
                      color: selected
                          ? AppColors.pureWhite
                          : AppColors.darkGrey,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      style,
                      style: AppTextStyles.caption.copyWith(
                        color: selected
                            ? AppColors.pureWhite
                            : AppColors.darkGrey,
                      ),
                    ),
                  ],
                ),
              ),
            );
          }).toList(),
        ),
      ],
    );
  }

  Widget _buildRecommendButton() {
    final isReady =
        _selectedGender != null &&
        _weightCtrl.text.trim().isNotEmpty &&
        _selectedStyle != null &&
        !_isLoading;

    return SizedBox(
      width: double.infinity,
      height: 50,
      child: ElevatedButton(
        onPressed: isReady ? _recommend : null,
        style: ElevatedButton.styleFrom(
          backgroundColor: isReady ? AppColors.pitchBlack : AppColors.lightGrey,
          foregroundColor: AppColors.pureWhite,
          disabledBackgroundColor: AppColors.lightGrey,
          disabledForegroundColor: AppColors.softGrey,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
          elevation: 0,
        ),
        child: _isLoading
            ? const Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: AppColors.pitchBlack,
                    ),
                  ),
                  SizedBox(width: 10),
                  Text(
                    'AI sedang meracik outfit...',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: AppColors.pitchBlack,
                    ),
                  ),
                ],
              )
            : Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.auto_awesome,
                    size: 18,
                    color: isReady ? AppColors.pureWhite : AppColors.softGrey,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    isReady ? 'Racik Outfit dengan AI' : 'Lengkapi Data',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: isReady ? AppColors.pureWhite : AppColors.softGrey,
                    ),
                  ),
                ],
              ),
      ),
    );
  }

  Widget _buildResultsHeader() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: AppColors.pureWhite,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.borderGrey),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: AppColors.pitchBlack,
              borderRadius: BorderRadius.circular(6),
            ),
            child: Text(
              'UKURAN: $_recommendedSize',
              style: AppTextStyles.labelSmall.copyWith(
                fontWeight: FontWeight.w700,
                color: AppColors.pureWhite,
                letterSpacing: 0.5,
              ),
            ),
          ),
          const SizedBox(width: 10),
          Text(
            '${_recommendations.length} produk',
            style: AppTextStyles.caption,
          ),
          const Spacer(),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
              color: _isAiPowered
                  ? AppColors.pitchBlack.withValues(alpha: 0.08)
                  : AppColors.lightGrey,
              borderRadius: BorderRadius.circular(6),
            ),
            child: Text(
              _isAiPowered ? 'AI Mix & Match' : 'Offline Mode',
              style: AppTextStyles.labelSmall.copyWith(
                fontSize: 10,
                fontWeight: FontWeight.w600,
                color: AppColors.pitchBlack,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAiSummaryCard() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.pureWhite,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.pitchBlack.withValues(alpha: 0.18)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.auto_awesome, size: 16, color: AppColors.pitchBlack),
              SizedBox(width: 6),
              Text(
                'Saran Personal AI Stylist',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: AppColors.pitchBlack,
                ),
              ),
            ],
          ),
          if (_stylingSummary.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              _stylingSummary,
              style: const TextStyle(
                fontSize: 12.5,
                color: AppColors.darkGrey,
                height: 1.45,
              ),
            ),
          ],
          if (_sizeReason.isNotEmpty) ...[
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: AppColors.offWhite,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(
                    Icons.straighten_rounded,
                    size: 15,
                    color: AppColors.pitchBlack,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      _sizeReason,
                      style: const TextStyle(
                        fontSize: 11.5,
                        color: AppColors.darkGrey,
                        height: 1.35,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildEmptyState() {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 32),
      child: Center(
        child: Column(
          children: [
            Icon(Icons.search_off_rounded, size: 48, color: AppColors.softGrey),
            const SizedBox(height: 12),
            Text(
              'Tidak ada rekomendasi untuk kriteria ini',
              style: AppTextStyles.priceTextSmall.copyWith(
                color: AppColors.softGrey,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'Coba ubah gaya atau naikkan budget maksimal',
              style: AppTextStyles.caption,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildProductCard(ProductModel product) {
    final size = product.availableSizes.contains(_recommendedSize)
        ? _recommendedSize
        : product.availableSizes.first;
    final reason = _itemReasons[product.id];

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: AppColors.pureWhite,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.borderGrey),
        boxShadow: [
          BoxShadow(
            color: AppColors.pitchBlack.withValues(alpha: 0.02),
            blurRadius: 6,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.all(10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: ProductImage(
                    imageUrl: product.imageUrl,
                    width: 72,
                    height: 72,
                    borderRadius: 8,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        product.name,
                        style: AppTextStyles.labelMedium.copyWith(
                          color: AppColors.pitchBlack,
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        _formatPrice(product.price),
                        style: AppTextStyles.priceTextSmall,
                      ),
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.pitchBlack,
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: Text(
                              size,
                              style: AppTextStyles.labelSmall.copyWith(
                                fontSize: 9,
                                color: AppColors.pureWhite,
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          if (product.stock <= 0)
                            Text(
                              'HABIS',
                              style: AppTextStyles.labelSmall.copyWith(
                                fontSize: 10,
                                fontWeight: FontWeight.w600,
                                color: AppColors.error,
                              ),
                            )
                          else
                            Text(
                              'Stok: ${product.stock}',
                              style: AppTextStyles.caption,
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
                GestureDetector(
                  onTap: product.stock > 0 ? () => _addToCart(product) : null,
                  child: Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: product.stock > 0
                          ? AppColors.pitchBlack
                          : AppColors.lightGrey,
                      borderRadius: BorderRadius.circular(8),
                      boxShadow: product.stock > 0
                          ? [
                              BoxShadow(
                                color:
                                    AppColors.pitchBlack.withValues(alpha: 0.1),
                                blurRadius: 6,
                                offset: const Offset(0, 2),
                              ),
                            ]
                          : null,
                    ),
                    child: Icon(
                      Icons.add_shopping_cart_rounded,
                      color: product.stock > 0
                          ? AppColors.pureWhite
                          : AppColors.softGrey,
                      size: 18,
                    ),
                  ),
                ),
              ],
            ),
            if (reason != null && reason.isNotEmpty) ...[
              const SizedBox(height: 8),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: AppColors.offWhite,
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  '💡 $reason',
                  style: const TextStyle(
                    fontSize: 11.5,
                    color: AppColors.darkGrey,
                    height: 1.35,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildTotalPrice() {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.lightGrey,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            'Total Harga',
            style: AppTextStyles.labelMedium.copyWith(
              color: AppColors.pitchBlack,
            ),
          ),
          Text(
            _formatPrice(_totalPrice),
            style: AppTextStyles.priceText,
          ),
        ],
      ),
    );
  }

  Widget _buildAddAllButton() {
    return SizedBox(
      width: double.infinity,
      height: 48,
      child: ElevatedButton(
        onPressed: _recommendations.isEmpty ? null : _addAllToCart,
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColors.pitchBlack,
          foregroundColor: AppColors.pureWhite,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
          elevation: 0,
        ),
        child: const Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.shopping_bag_outlined, size: 18),
            SizedBox(width: 8),
            Text(
              'Masukkan Semua ke Keranjang',
              style: AppTextStyles.labelMedium,
            ),
          ],
        ),
      ),
    );
  }
}
