import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../../../../core/database/hive_db.dart';
import '../../../../core/services/gemini_ai_service.dart';
import '../../../../core/services/supabase_service.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../domain/models/chat_message_model.dart';

class ChatScreen extends StatefulWidget {
  final VoidCallback? onBack;
  const ChatScreen({super.key, this.onBack});

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final _db = HiveDb.instance;
  final _msgCtrl = TextEditingController();
  final _scrollCtrl = ScrollController();
  final _imagePicker = ImagePicker();
  late String _email;
  late String _name;
  bool _isLoading = false;
  String _filterType = 'all'; // 'all', 'private', 'order'
  bool _isAiMode = false; // default to admin chat so user messages reach admin
  bool _aiTyping = false;
  final List<Map<String, String>> _aiMessages = [];
  Timer? _pollTimer;

  @override
  void initState() {
    super.initState();
    final session = _db.getUserSession();
    _email = session?['email'] as String? ?? '';
    _name = session?['name'] as String? ?? 'User';
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _syncMessages();
      _markRead();
      _scrollToBottom();
    });
    _pollTimer = Timer.periodic(const Duration(seconds: 5), (_) {
      if (mounted && !_isAiMode) _syncMessages(silent: true);
    });
  }

  Future<void> _syncMessages({bool silent = false}) async {
    if (_email.isEmpty) return;
    try {
      await SupabaseService.syncMessagesForUser(_email);
      if (!mounted) return;
      if (!silent) {
        _markRead();
      }
      setState(() {});
    } catch (_) {}
  }

  @override
  void dispose() {
    _pollTimer?.cancel();
    _msgCtrl.dispose();
    _scrollCtrl.dispose();
    super.dispose();
  }

  void _markRead() {
    _db.markMessagesRead(_email);
    setState(() {});
  }

  List<ChatMessageModel> get _allMessages => _db.getMessages(_email);

  List<ChatMessageModel> get _filteredMessages {
    if (_filterType == 'all') return _allMessages;
    if (_filterType == 'private') {
      // Messages WITHOUT receiverEmail (direct private chat)
      return _allMessages.where((m) => m.receiverEmail == null || m.receiverEmail!.isEmpty).toList();
    }
    if (_filterType == 'order') {
      // Messages WITH receiverEmail (order context from admin)
      return _allMessages.where((m) => m.receiverEmail != null && m.receiverEmail!.isNotEmpty).toList();
    }
    return _allMessages;
  }

  Future<void> _pickImage() async {
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      backgroundColor: AppColors.pureWhite,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.camera_alt, color: AppColors.pitchBlack),
              title: const Text('Kamera'),
              onTap: () => Navigator.pop(ctx, ImageSource.camera),
            ),
            ListTile(
              leading: const Icon(Icons.photo_library, color: AppColors.pitchBlack),
              title: const Text('Galeri Foto'),
              onTap: () => Navigator.pop(ctx, ImageSource.gallery),
            ),
          ],
        ),
      ),
    );

    if (source == null) return;

    try {
      final pickedFile = await _imagePicker.pickImage(
        source: source,
        maxWidth: 1024,
        maxHeight: 1024,
        imageQuality: 80,
      );

      if (pickedFile != null) {
        _sendImage(pickedFile.path);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Gagal memilih foto')),
        );
      }
    }
  }

  void _sendImage(String imagePath) {
    _db.sendMessage(
      ChatMessageModel(
        id: DateTime.now().millisecondsSinceEpoch.toString(),
        senderEmail: _email,
        senderName: _name,
        senderRole: 'user',
        message: 'Mengirim foto',
        timestamp: DateTime.now(),
        receiverEmail: 'admin@admin.com',
        imageUrl: imagePath,
      ),
    );
    setState(() {});
    _scrollToBottom();
  }

  void _send() {
    final text = _msgCtrl.text.trim();
    if (text.isEmpty || _isLoading || _aiTyping) return;

    if (_isAiMode) {
      _sendToAi(text);
      return;
    }

    setState(() => _isLoading = true);
    _msgCtrl.clear();

    _db.sendMessage(
      ChatMessageModel(
        id: DateTime.now().millisecondsSinceEpoch.toString(),
        senderEmail: _email,
        senderName: _name,
        senderRole: 'user',
        message: text,
        timestamp: DateTime.now(),
        receiverEmail: 'admin@admin.com', // Admin email
      ),
    );

    setState(() => _isLoading = false);
    _scrollToBottom();
  }

  Future<void> _sendToAi(String text) async {
    _msgCtrl.clear();
    setState(() {
      _aiMessages.add({'role': 'user', 'text': text});
      _aiTyping = true;
    });
    _scrollToBottom();

    try {
      final session = _db.getUserSession();
      final userId = session?['id'] as String? ?? '';
      final walletBalance = _db.getWalletBalance();
      final pointsBalance = _db.getPointsBalanceByEmail(_email);

      final categories = _db.getCategories().map((c) => c.name).toList();

      final products = _db
          .getActiveProducts()
          .map(
            (p) => {
              'nama': p.name,
              'kategori': p.category,
              'harga': p.price.toInt(),
              'rating': p.rating,
              'jumlahUlasan': p.reviewCount,
              'beratGram': p.weight.toInt(),
              'deskripsi': p.description,
              'stokPerUkuran': p.stockPerSize,
              'totalStok': p.stock,
            },
          )
          .toList();

      final activeVouchers = _db
          .getVouchers()
          .where((v) => v['isActive'] == true)
          .map(
            (v) => {
              'kode': v['code'],
              'judul': v['title'] ?? v['name'] ?? '',
              'diskon': v['discountValue'] ?? v['discount'] ?? 0,
              'tipe': v['discountType'] ?? 'fixed',
              'minBelanja': v['minPurchase'] ?? 0,
            },
          )
          .toList();

      final orders = _db
          .getOrders()
          .where((o) =>
              o.userId == _email || (userId.isNotEmpty && o.userId == userId))
          .map(
            (o) => {
              'noOrder': o.orderNumber,
              'tanggalOrder': o.orderDate.toIso8601String().substring(0, 10),
              'produk': o.items.map((i) => i.name).toList(),
              'status': o.status.displayName,
              'metodeBayar': o.paymentMethod.displayName,
              'kurir': '${o.courier ?? "-"} ${o.courierService ?? ""}'.trim(),
              'ongkir': o.shippingCost.toInt(),
              'total': o.totalPrice.toInt(),
              'resi': o.trackingNumber ?? 'Belum dikirim',
              'sudahVerifikasiQR': o.isVerified,
              'garansiAktif': o.isWarrantyActive,
              'batasGaransi':
                  o.warrantyExpiresAt?.toIso8601String().substring(0, 10) ?? '-',
              'kodeManual': o.manualCode ?? '-',
              'statusRetur': o.returnStatus,
            },
          )
          .toList();

      final complaints = _db
          .getComplaints(userEmail: _email)
          .map(
            (c) => {
              'noOrder': c['orderNumber'],
              'status': c['status'],
              'alasan': c['description'],
            },
          )
          .toList();

      final systemInstruction = '''
Kamu adalah Asisten Toko AI 24/7 resmi dari "Republik Casual" (toko fashion streetwear & casual Indonesia).
Profil Pembeli Saat Ini:
- Nama: $_name
- Email: $_email
- Saldo Dompet Digital RC: Rp ${walletBalance.toInt()}
- Poin RC: $pointsBalance poin

Aturan Menjawab:
1. Jawab singkat, ramah, jelas, dan pakai bahasa Indonesia yang santai & sopan.
2. JANGAN pernah menggunakan simbol Markdown seperti ** (bintang dua), * (bintang satu), atau # (pagar). Tulis dengan teks biasa yang rapi saja (boleh pakai angka 1, 2, 3 atau tanda •).
3. Gunakan data real-time toko, promo voucher, akun, dan pesanan user di bawah ini. Jangan mengarang stok, harga, atau status pesanan.
4. Pengetahuan Kebijakan & Panduan Lengkap Toko Republik Casual:
   - Kategori Produk: ${categories.join(', ')}.
   - Metode Pembayaran: HANYA Dompet Digital RC (bisa Top Up saldo & tukar poin) dan COD (Bayar di Tempat). Tidak melayani pembayaran QRIS langsung saat checkout.
   - Pengiriman: Resi dibuat otomatis saat admin mengirim pesanan. Pembeli bisa cek resi di menu Riwayat Pesanan -> Detail Pesanan.
   - Cara Klaim Garansi QR 7 Hari:
     1) Buka menu Riwayat Pesanan saat status pesanan sudah "Dikirim".
     2) Klik tombol "Konfirmasi & Garansi".
     3) Pilih "Scan Kamera" untuk memindai QR stiker pada kemasan paket, atau "Foto Galeri", atau ketik kode manual (VERIF-XXXX) yang ada di stiker paket.
     4) Setelah cocok, status pesanan jadi "Selesai" dan Garansi Retur 7 Hari otomatis aktif.
     5) Jika bungkus paket terlanjur dibuang, user tetap bisa pilih opsi "Bungkus paket sudah dibuang/hilang", pesanan selesai tapi garansi/retur hangus (hanya bisa beri ulasan).
   - Cara Ajukan Komplain / Retur: Hanya bisa diajukan jika garansi masih aktif (< 7 hari sejak verifikasi QR). Buka Riwayat Pesanan -> klik "Komplain" -> sertakan deskripsi & foto bukti.
   - Fitur AI Stylist: User bisa minta rekomendasi outfit & ukuran otomatis sesuai berat badan, tinggi, budget, dan acara di tab AI Stylist.
5. Jika user minta bicara dengan admin manusia atau komplain kompleks, sarankan klik tab "Chat Admin" di bagian atas layar.

Katalog Produk Real-Time:
${jsonEncode(products)}

Voucher & Promo Aktif Saat Ini:
${jsonEncode(activeVouchers)}

Riwayat Pesanan Pembeli Ini:
${jsonEncode(orders)}

Riwayat Komplain Pembeli Ini:
${jsonEncode(complaints)}
''';

      // Hanya kirim riwayat percakapan yang valid (hindari pesan error fallback)
      final historyContents = _aiMessages
          .where((m) =>
              !(m['text'] ?? '').startsWith('Maaf, Asisten AI sedang gangguan'))
          .map(
            (m) => {
              'role': m['role'] == 'user' ? 'user' : 'model',
              'parts': [
                {'text': m['text'] ?? ''},
              ],
            },
          )
          .toList();

      String reply;
      try {
        reply = await GeminiAiService.chat(
          contents: historyContents,
          systemInstruction: systemInstruction,
        );
      } catch (_) {
        // Retry 1x jika terjadi gangguan jaringan sesaat
        await Future.delayed(const Duration(milliseconds: 600));
        reply = await GeminiAiService.chat(
          contents: historyContents,
          systemInstruction: systemInstruction,
        );
      }

      final cleanReply = reply.replaceAll('**', '').replaceAll('*', '').trim();

      if (!mounted) return;
      setState(() {
        _aiMessages.add({'role': 'ai', 'text': cleanReply});
        _aiTyping = false;
      });
    } catch (e) {
      debugPrint('AI Chat Error: $e');
      if (!mounted) return;
      setState(() {
        _aiMessages.add({
          'role': 'ai',
          'text':
              'Maaf, Asisten AI sedang gangguan koneksi. Kamu bisa beralih ke tab "Chat Admin" di atas untuk langsung terhubung ke CS kami ya!',
        });
        _aiTyping = false;
      });
    }
    _scrollToBottom();
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollCtrl.hasClients) {
        _scrollCtrl.animateTo(
          _scrollCtrl.position.maxScrollExtent,
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOut,
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      color: AppColors.pureWhite,
      child: SafeArea(
        child: Scaffold(
      backgroundColor: AppColors.offWhite,
      appBar: _buildAppBar(),
      body: Column(
        children: [
          // Mode Switcher: Asisten AI vs Chat Admin
          Container(
            color: AppColors.pureWhite,
            padding: const EdgeInsets.fromLTRB(16, 6, 16, 10),
            child: Row(
              children: [
                Expanded(
                  child: _buildModeTab(
                    label: 'Asisten AI (24/7)',
                    icon: Icons.auto_awesome,
                    selected: _isAiMode,
                    onTap: () => setState(() => _isAiMode = true),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _buildModeTab(
                    label: 'Chat Admin',
                    icon: Icons.support_agent_rounded,
                    selected: !_isAiMode,
                    onTap: () => setState(() => _isAiMode = false),
                  ),
                ),
              ],
            ),
          ),
          if (!_isAiMode)
            Container(
              margin: const EdgeInsets.fromLTRB(16, 8, 16, 0),
              child: Row(
                children: [
                  _buildFilterChip('Semua', 'all'),
                  const SizedBox(width: 8),
                  _buildFilterChip('Pribadi', 'private'),
                  const SizedBox(width: 8),
                  _buildFilterChip('Pesanan', 'order'),
                ],
              ),
            ),
          Expanded(
            child: _isAiMode
                ? _buildAiChatBody()
                : (_filteredMessages.isEmpty
                    ? _buildEmpty()
                    : ListView.builder(
                        controller: _scrollCtrl,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 12,
                        ),
                        itemCount: _filteredMessages.length,
                        itemBuilder: (context, index) {
                          final msg = _filteredMessages[index];
                          final isMe = msg.senderRole == 'user';
                          return _buildBubble(msg, isMe);
                        },
                      )),
          ),
          _buildInputBar(),
        ],
      ),
        ),
      ),
    );
  }

  Widget _buildModeTab({
    required String label,
    required IconData icon,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 9),
        decoration: BoxDecoration(
          color: selected ? AppColors.pitchBlack : AppColors.lightGrey,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              size: 15,
              color: selected ? AppColors.pureWhite : AppColors.darkGrey,
            ),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: selected ? AppColors.pureWhite : AppColors.darkGrey,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAiChatBody() {
    if (_aiMessages.isEmpty) {
      final quickQuestions = [
        'Produk apa saja yang lagi ready stok?',
        'Cek status pesanan saya dong',
        'Gimana cara klaim garansi QR 7 hari?',
      ];
      return SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            const SizedBox(height: 16),
            Container(
              width: 64,
              height: 64,
              decoration: const BoxDecoration(
                color: AppColors.pitchBlack,
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.auto_awesome,
                color: AppColors.pureWhite,
                size: 30,
              ),
            ),
            const SizedBox(height: 14),
            const Text(
              'Asisten Toko AI 24/7',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: AppColors.pitchBlack,
              ),
            ),
            const SizedBox(height: 6),
            const Text(
              'Tanyakan stok ukuran, status resi pesanan, atau info garansi kapan saja.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 12.5, color: AppColors.softGrey),
            ),
            const SizedBox(height: 18),
            ...quickQuestions.map(
              (q) => Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: SizedBox(
                  width: double.infinity,
                  child: OutlinedButton(
                    onPressed: () => _sendToAi(q),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.pitchBlack,
                      backgroundColor: AppColors.pureWhite,
                      side: const BorderSide(color: AppColors.borderGrey),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 12,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        q,
                        style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      );
    }

    return ListView.builder(
      controller: _scrollCtrl,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      itemCount: _aiMessages.length + (_aiTyping ? 1 : 0),
      itemBuilder: (context, index) {
        if (_aiTyping && index == _aiMessages.length) {
          return Align(
            alignment: Alignment.centerLeft,
            child: Container(
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: AppColors.pureWhite,
                borderRadius: BorderRadius.circular(14),
              ),
              child: const Text(
                'Asisten AI sedang mengetik...',
                style: TextStyle(
                  fontSize: 12.5,
                  color: AppColors.softGrey,
                  fontStyle: FontStyle.italic,
                ),
              ),
            ),
          );
        }

        final item = _aiMessages[index];
        final isMe = item['role'] == 'user';
        return Align(
          alignment: isMe ? Alignment.centerRight : Alignment.centerLeft,
          child: Container(
            margin: const EdgeInsets.only(bottom: 8),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            constraints: BoxConstraints(
              maxWidth: MediaQuery.of(context).size.width * 0.78,
            ),
            decoration: BoxDecoration(
              color: isMe ? AppColors.pitchBlack : AppColors.pureWhite,
              borderRadius: BorderRadius.only(
                topLeft: const Radius.circular(14),
                topRight: const Radius.circular(14),
                bottomLeft: isMe ? const Radius.circular(14) : Radius.zero,
                bottomRight: isMe ? Radius.zero : const Radius.circular(14),
              ),
              boxShadow: isMe
                  ? null
                  : [
                      BoxShadow(
                        color: AppColors.pitchBlack.withValues(alpha: 0.04),
                        blurRadius: 6,
                        offset: const Offset(0, 2),
                      ),
                    ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (!isMe) ...[
                  const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.auto_awesome,
                        size: 12,
                        color: AppColors.pitchBlack,
                      ),
                      SizedBox(width: 4),
                      Text(
                        'Asisten AI',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: AppColors.darkGrey,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                ],
                Text(
                  item['text'] ?? '',
                  style: AppTextStyles.priceTextSmall.copyWith(
                    color: isMe ? AppColors.pureWhite : AppColors.pitchBlack,
                    height: 1.35,
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildFilterChip(String label, String value) {
    final isSelected = _filterType == value;
    return GestureDetector(
      onTap: () => setState(() {
        _filterType = value;
        _scrollToBottom();
      }),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        decoration: BoxDecoration(
          gradient: isSelected ? AppColors.blackGradient : null,
          color: isSelected ? null : AppColors.lightGrey,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: isSelected ? AppColors.pureWhite : AppColors.softGrey,
          ),
        ),
      ),
    );
  }

  // ============================================================
  // APP BAR
  // ============================================================
  PreferredSizeWidget _buildAppBar() {
    return AppBar(
      backgroundColor: AppColors.pureWhite,
      elevation: 0,
      primary: false,
      leading: IconButton(
        icon: const Icon(
          Icons.arrow_back_ios_new,
          color: AppColors.pitchBlack,
          size: 18,
        ),
        onPressed: () {
          _markRead();
          if (widget.onBack != null) widget.onBack!();
          Navigator.pop(context);
        },
      ),
      title: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              gradient: AppColors.blackGradient,
              borderRadius: BorderRadius.circular(10),
            ),
            child: const Center(
              child: Icon(
                Icons.headset_mic_rounded,
                color: AppColors.pureWhite,
                size: 20,
              ),
            ),
          ),
          const SizedBox(width: 10),
          const Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Customer Service',
                style: AppTextStyles.labelLarge,
              ),
              Text(
                'Republik Casual',
                style: AppTextStyles.labelSmall,
              ),
            ],
          ),
        ],
      ),
      centerTitle: false,
    );
  }

  // ============================================================
  // EMPTY STATE
  // ============================================================
  Widget _buildEmpty() {
    final icon = _filterType == 'private'
        ? Icons.person_outline
        : _filterType == 'order'
            ? Icons.receipt_long
            : Icons.chat_outlined;
    final title = _filterType == 'private'
        ? 'Belum ada chat pribadi'
        : _filterType == 'order'
            ? 'Belum ada chat pesanan'
            : 'Belum ada pesan';
    final subtitle = _filterType == 'private'
        ? 'Chat pribadi dengan admin akan muncul di sini.'
        : _filterType == 'order'
            ? 'Chat tentang pesanan dari admin akan muncul di sini.'
            : 'Kirim pesan untuk bertanya atau menghubungi admin.';

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 88,
              height: 88,
              decoration: BoxDecoration(
                color: AppColors.lightGrey,
                borderRadius: BorderRadius.circular(24),
                border: Border.all(color: AppColors.borderGrey),
              ),
              child: Icon(icon, size: 40, color: AppColors.softGrey),
            ),
            const SizedBox(height: 18),
            Text(
              title,
              style: AppTextStyles.heading4.copyWith(
                fontWeight: FontWeight.w700,
                color: AppColors.pitchBlack,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              subtitle,
              style: AppTextStyles.bodySmall.copyWith(
                color: AppColors.softGrey,
                height: 1.5,
              ),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }

  // ============================================================
  // MESSAGE BUBBLE
  // ============================================================
  Widget _buildBubble(ChatMessageModel msg, bool isMe) {
    // Handle image message
    if (msg.isImageMessage) {
      return Align(
        alignment: isMe ? Alignment.centerRight : Alignment.centerLeft,
        child: Container(
          margin: const EdgeInsets.only(bottom: 8),
          constraints: BoxConstraints(
            maxWidth: MediaQuery.of(context).size.width * 0.65,
          ),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            boxShadow: [
              BoxShadow(
                color: AppColors.pitchBlack.withValues(alpha: 0.1),
                blurRadius: 8,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Image.file(
                  File(msg.imageUrl!),
                  width: double.infinity,
                  fit: BoxFit.cover,
                  errorBuilder: (context, error, stackTrace) => Container(
                    height: 150,
                    color: AppColors.lightGrey,
                    child: const Center(
                      child: Icon(Icons.broken_image, color: AppColors.softGrey),
                    ),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.all(8),
                  color: isMe ? AppColors.pitchBlack : AppColors.pureWhite,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (!isMe) ...[
                        Text(
                          msg.senderName,
                          style: AppTextStyles.labelSmall.copyWith(
                            color: AppColors.darkGrey,
                          ),
                        ),
                        const SizedBox(width: 8),
                      ],
                      Text(
                        _formatTime(msg.timestamp),
                        style: AppTextStyles.caption.copyWith(
                          fontSize: 10,
                          color: isMe ? AppColors.pureWhite.withValues(alpha: 0.6) : AppColors.softGrey,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    // Text message
    return Align(
      alignment: isMe ? Alignment.centerRight : Alignment.centerLeft,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: MediaQuery.of(context).size.width * 0.76,
        ),
        child: Container(
          margin: const EdgeInsets.only(bottom: 8),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            color: isMe ? AppColors.pitchBlack : AppColors.pureWhite,
            borderRadius: BorderRadius.only(
              topLeft: const Radius.circular(16),
              topRight: const Radius.circular(16),
              bottomLeft: isMe ? const Radius.circular(16) : const Radius.circular(4),
              bottomRight: isMe ? const Radius.circular(4) : const Radius.circular(16),
            ),
            border: isMe
                ? null
                : Border.all(color: AppColors.borderGrey.withValues(alpha: 0.7)),
            boxShadow: [
              BoxShadow(
                color: AppColors.pitchBlack.withValues(alpha: isMe ? 0.08 : 0.04),
                blurRadius: 8,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (!isMe) ...[
                Text(
                  msg.senderName,
                  style: AppTextStyles.labelSmall.copyWith(
                    color: AppColors.darkGrey,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 4),
              ],
              Text(
                msg.message,
                style: AppTextStyles.priceTextSmall.copyWith(
                  color: isMe ? AppColors.pureWhite : AppColors.pitchBlack,
                  height: 1.35,
                  fontSize: 14,
                ),
              ),
              const SizedBox(height: 5),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    _formatTime(msg.timestamp),
                    style: AppTextStyles.caption.copyWith(
                      fontSize: 10,
                      color: isMe
                          ? AppColors.pureWhite.withValues(alpha: 0.6)
                          : AppColors.softGrey,
                    ),
                  ),
                  if (isMe) ...[
                    const SizedBox(width: 4),
                    Icon(
                      Icons.done_all_rounded,
                      size: 13,
                      color: AppColors.success,
                    ),
                  ],
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ============================================================
  // INPUT BAR
  // ============================================================
  Widget _buildInputBar() {
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 8, 8, 12),
      decoration: BoxDecoration(
        color: AppColors.pureWhite,
        boxShadow: [
          BoxShadow(
            color: AppColors.pitchBlack.withValues(alpha: 0.04),
            blurRadius: 8,
            offset: const Offset(0, -2),
          ),
        ],
      ),
      child: Row(
        children: [
          if (!_isAiMode) ...[
            // Camera Button
            GestureDetector(
              onTap: _pickImage,
              child: Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  gradient: AppColors.softBlackGradient,
                  borderRadius: BorderRadius.circular(22),
                ),
                child: const Icon(
                  Icons.camera_alt,
                  color: AppColors.pureWhite,
                  size: 20,
                ),
              ),
            ),
            const SizedBox(width: 8),
          ],
          // Text Input
          Expanded(
            child: Container(
              decoration: BoxDecoration(
                color: AppColors.lightGrey,
                borderRadius: BorderRadius.circular(24),
                border: Border.all(color: AppColors.borderGrey.withValues(alpha: 0.7)),
              ),
              child: TextField(
                controller: _msgCtrl,
                textInputAction: TextInputAction.send,
                onSubmitted: (_) => _send(),
                style: AppTextStyles.priceTextSmall,
                decoration: InputDecoration(
                  hintText: _isAiMode ? 'Tanya Asisten AI...' : 'Tulis pesan...',
                  hintStyle: AppTextStyles.caption.copyWith(fontSize: 14),
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 12,
                  ),
                  border: InputBorder.none,
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          GestureDetector(
            onTap: _send,
            child: Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                gradient: AppColors.blackGradient,
                borderRadius: BorderRadius.circular(22),
                boxShadow: [
                  BoxShadow(
                    color: AppColors.pitchBlack.withValues(alpha: 0.15),
                    blurRadius: 8,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: (_isLoading || _aiTyping)
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: AppColors.pureWhite,
                      ),
                    )
                  : const Icon(
                      Icons.send_rounded,
                      color: AppColors.pureWhite,
                      size: 20,
                    ),
            ),
          ),
        ],
      ),
    );
  }

  // ============================================================
  // HELPER
  // ============================================================
  String _formatTime(DateTime dt) {
    final now = DateTime.now();
    final diff = now.difference(dt);

    if (diff.inMinutes < 1) return 'Baru saja';
    if (diff.inHours < 1) return '${diff.inMinutes}m';
    if (diff.inDays < 1) {
      return '${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}';
    }
    if (diff.inDays < 7) return '${diff.inDays}h';
    return '${dt.day}/${dt.month}/${dt.year}';
  }
}
