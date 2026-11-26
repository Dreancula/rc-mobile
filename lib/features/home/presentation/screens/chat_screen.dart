import 'package:flutter/material.dart';
import '../../../../core/database/hive_db.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../domain/models/chat_message_model.dart';
import 'package:image_picker/image_picker.dart';
import 'dart:io';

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

  @override
  void initState() {
    super.initState();
    final session = _db.getUserSession();
    _email = session?['email'] as String? ?? '';
    _name = session?['name'] as String? ?? 'User';
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _markRead();
      _scrollToBottom();
    });
  }

  @override
  void dispose() {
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
    if (text.isEmpty || _isLoading) return;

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
    return Scaffold(
      backgroundColor: AppColors.offWhite,
      appBar: _buildAppBar(),
      body: Column(
        children: [
          // Filter Tabs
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
            child: _filteredMessages.isEmpty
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
                  ),
          ),
          _buildInputBar(),
        ],
      ),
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
                shape: BoxShape.circle,
              ),
              child: Icon(
                _filterType == 'private'
                    ? Icons.person_outline
                    : _filterType == 'order'
                        ? Icons.receipt_long
                        : Icons.chat_outlined,
                size: 36,
                color: AppColors.softGrey,
              ),
            ),
            const SizedBox(height: 16),
            Text(
              _filterType == 'private'
                  ? 'Belum ada chat pribadi'
                  : _filterType == 'order'
                      ? 'Belum ada chat pesanan'
                      : 'Belum ada pesan',
              style: AppTextStyles.buttonText.copyWith(
                color: AppColors.pitchBlack,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              _filterType == 'private'
                  ? 'Chat pribadi dengan admin\nakan muncul di sini'
                  : _filterType == 'order'
                      ? 'Chat tentang pesanan\ndari admin akan muncul di sini'
                      : 'Kirim pesan untuk bertanya\natau menghubungi admin',
              style: AppTextStyles.labelMedium,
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
      child: Container(
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        constraints: BoxConstraints(
          maxWidth: MediaQuery.of(context).size.width * 0.75,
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
              Text(
                msg.senderName,
                style: AppTextStyles.labelSmall.copyWith(
                  color: AppColors.darkGrey,
                ),
              ),
              const SizedBox(height: 4),
            ],
            Text(
              msg.message,
              style: AppTextStyles.priceTextSmall.copyWith(
                color: isMe ? AppColors.pureWhite : AppColors.pitchBlack,
                height: 1.3,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              _formatTime(msg.timestamp),
              style: AppTextStyles.caption.copyWith(
                fontSize: 10,
                color: isMe
                    ? AppColors.pureWhite.withValues(alpha: 0.5)
                    : AppColors.softGrey,
              ),
            ),
          ],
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
          // Text Input
          Expanded(
            child: Container(
              decoration: BoxDecoration(
                color: AppColors.lightGrey,
                borderRadius: BorderRadius.circular(24),
              ),
              child: TextField(
                controller: _msgCtrl,
                textInputAction: TextInputAction.send,
                onSubmitted: (_) => _send(),
                style: AppTextStyles.priceTextSmall,
                decoration: InputDecoration(
                  hintText: 'Tulis pesan...',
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
              child: _isLoading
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
