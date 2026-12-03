import 'package:flutter/material.dart';

import '../../../core/services/kitsune_preferences.dart';
import '../../../core/services/kitsune_services.dart';

const _background = Color(0xFF0D0B13);
const _surface = Color(0xFF1D1726);
const _mutedText = Color(0xFFA69BAF);
const _accent = Color(0xFFF178A7);

class ProfileSettingsScreen extends StatefulWidget {
  const ProfileSettingsScreen({
    required this.title,
    this.onLogout,
    this.displayName = '',
    this.isPro = false,
    this.proUntil,
    this.onPlanChanged,
    this.onDisplayNameChanged,
    this.onOpenDownloads,
    super.key,
  });

  final String title;
  final VoidCallback? onLogout;
  final String displayName;
  final bool isPro;
  final DateTime? proUntil;
  final Future<void> Function(bool pro)? onPlanChanged;
  final Future<void> Function(String name)? onDisplayNameChanged;
  final VoidCallback? onOpenDownloads;

  @override
  State<ProfileSettingsScreen> createState() => _ProfileSettingsScreenState();
}

class _ProfileSettingsScreenState extends State<ProfileSettingsScreen> {
  String _quality = 'Otomatis';
  String _subtitleLanguage = 'Indonesia';
  String _audioLanguage = 'Jepang';
  bool _animeNotifications = true;
  bool _newEpisodeNotifications = true;
  bool _downloadWifiOnly = true;
  bool _accountPrivate = false;
  late String _displayName =
      widget.displayName.isEmpty ? 'Pengguna Kitsune' : widget.displayName;
  late bool _isPro = widget.isPro;
  bool _planBusy = false;
  KitsunePreferences? _prefs;
  bool _prefsAttached = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_prefsAttached) return;
    _prefsAttached = true;
    final prefs = KitsuneScope.maybeOf(context)?.preferences;
    if (prefs == null) return;
    _prefs = prefs;
    _quality = prefs.quality;
    _subtitleLanguage = prefs.subtitleLanguage;
    _audioLanguage = prefs.audioLanguage;
    _animeNotifications = prefs.animeNotifications;
    _newEpisodeNotifications = prefs.newEpisodeNotifications;
    _downloadWifiOnly = prefs.downloadWifiOnly;
    _accountPrivate = prefs.accountPrivate;
  }

  @override
  void didUpdateWidget(covariant ProfileSettingsScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.displayName != widget.displayName &&
        widget.displayName.isNotEmpty) {
      _displayName = widget.displayName;
    }
    if (oldWidget.isPro != widget.isPro) _isPro = widget.isPro;
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: _background,
        appBar: AppBar(
          backgroundColor: _background,
          foregroundColor: Colors.white,
          title: Text(widget.title),
        ),
        body: SafeArea(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
            children: [
              if (widget.title == 'Kualitas Video') _videoQuality(),
              if (widget.title == 'Unduhan & Penyimpanan') _downloads(),
              if (widget.title == 'Notifikasi') _notifications(),
              if (widget.title == 'Subtitle & Bahasa') _language(),
              if (widget.title == 'Pengaturan Akun') _account(),
              if (widget.title == 'Premium') _premium(),
            ],
          ),
        ),
      );

  Widget _videoQuality() => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _intro('Atur kualitas untuk pengalaman menontonmu.',
              Icons.high_quality_outlined),
          const SizedBox(height: 18),
          _group([
            for (final quality in ['Otomatis', '1080p', '720p', '480p'])
              ListTile(
                key: ValueKey('quality-$quality'),
                leading: Icon(
                  _quality == quality
                      ? Icons.radio_button_checked
                      : Icons.radio_button_off,
                  color: _quality == quality ? _accent : _mutedText,
                ),
                title: Text(quality, style: _titleStyle),
                subtitle:
                    Text(_qualityDescription(quality), style: _detailStyle),
                onTap: () {
                  setState(() => _quality = quality);
                  _prefs?.setQuality(quality);
                },
              ),
          ]),
          const SizedBox(height: 12),
          _note('Pilihan kualitas tersimpan pada akunmu.'),
        ],
      );

  String _qualityDescription(String quality) => switch (quality) {
        'Otomatis' => 'Menyesuaikan koneksi',
        '1080p' => 'Resolusi tinggi',
        '720p' => 'Resolusi sedang',
        _ => 'Hemat penggunaan data',
      };

  Widget _downloads() => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _intro('Atur preferensi unduhan pada perangkat ini.',
              Icons.download_outlined),
          const SizedBox(height: 18),
          _group([
            SwitchListTile(
              key: const ValueKey('download-wifi-only'),
              value: _downloadWifiOnly,
              activeThumbColor: _accent,
              title: Text('Unduh lewat Wi-Fi saja', style: _titleStyle),
              subtitle: Text('Mencegah unduhan memakai data seluler',
                  style: _detailStyle),
              onChanged: (value) {
                setState(() => _downloadWifiOnly = value);
                _prefs?.setDownloadWifiOnly(value);
              },
            ),
            const Divider(height: 1, color: Color(0xFF393044)),
            ListTile(
              leading: const Icon(Icons.folder_open_outlined, color: _accent),
              title: Text('Kelola berkas unduhan', style: _titleStyle),
              subtitle:
                  Text('Lihat daftar unduhan di Koleksi', style: _detailStyle),
              trailing: const Icon(Icons.chevron_right, color: _mutedText),
              onTap: () {
                if (widget.onOpenDownloads != null) {
                  Navigator.of(context).pop();
                  widget.onOpenDownloads!();
                } else {
                  Navigator.pushNamed(context, '/library/downloads');
                }
              },
            ),
          ]),
          const SizedBox(height: 12),
          _note('Preferensi ini berlaku untuk unduhan dalam aplikasi.'),
        ],
      );

  Widget _notifications() => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _intro('Pilih kabar yang ingin kamu terima.',
              Icons.notifications_none_rounded),
          const SizedBox(height: 18),
          _group([
            SwitchListTile(
              key: const ValueKey('notification-anime'),
              value: _animeNotifications,
              activeThumbColor: _accent,
              title: Text('Anime baru', style: _titleStyle),
              subtitle:
                  Text('Info judul dan rekomendasi baru', style: _detailStyle),
              onChanged: (value) {
                setState(() => _animeNotifications = value);
                _prefs?.setAnimeNotifications(value);
              },
            ),
            const Divider(height: 1, color: Color(0xFF393044)),
            SwitchListTile(
              key: const ValueKey('notification-episodes'),
              value: _newEpisodeNotifications,
              activeThumbColor: _accent,
              title: Text('Episode terbaru', style: _titleStyle),
              subtitle:
                  Text('Pembaruan dari daftar tontonan', style: _detailStyle),
              onChanged: (value) {
                setState(() => _newEpisodeNotifications = value);
                _prefs?.setNewEpisodeNotifications(value);
              },
            ),
          ]),
          const SizedBox(height: 12),
          _note(
              'Preferensi notifikasi tersimpan di akunmu. Push notification sistem belum terhubung.'),
        ],
      );

  Widget _language() => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _intro('Pilih bahasa teks dan audio pilihanmu.',
              Icons.subtitles_outlined),
          const SizedBox(height: 18),
          _group([
            _choiceTile(
              title: 'Bahasa subtitle',
              value: _subtitleLanguage,
              options: const ['Indonesia', 'English', 'Nonaktif'],
              onChanged: (value) {
                setState(() => _subtitleLanguage = value);
                _prefs?.setSubtitleLanguage(value);
              },
              keyName: 'subtitle-language',
            ),
            const Divider(height: 1, color: Color(0xFF393044)),
            _choiceTile(
              title: 'Bahasa audio',
              value: _audioLanguage,
              options: const ['Jepang', 'Indonesia', 'English'],
              onChanged: (value) {
                setState(() => _audioLanguage = value);
                _prefs?.setAudioLanguage(value);
              },
              keyName: 'audio-language',
            ),
          ]),
          const SizedBox(height: 12),
          _note('Bahasa yang tersedia bergantung pada judul yang diputar.'),
        ],
      );

  Widget _choiceTile({
    required String title,
    required String value,
    required List<String> options,
    required ValueChanged<String> onChanged,
    required String keyName,
  }) =>
      ListTile(
        title: Text(title, style: _titleStyle),
        trailing: DropdownButton<String>(
          key: ValueKey(keyName),
          value: value,
          dropdownColor: _surface,
          style: _titleStyle,
          underline: const SizedBox.shrink(),
          items: [
            for (final option in options)
              DropdownMenuItem(value: option, child: Text(option)),
          ],
          onChanged: (next) {
            if (next != null) onChanged(next);
          },
        ),
      );

  Widget _account() => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _intro('Kelola informasi profil pada perangkat ini.',
              Icons.manage_accounts_outlined),
          const SizedBox(height: 18),
          _group([
            ListTile(
              title: Text('Nama tampilan', style: _detailStyle),
              subtitle: Text(_displayName, style: _titleStyle),
              trailing: const Icon(Icons.edit_outlined, color: _accent),
              onTap: _editDisplayName,
            ),
            const Divider(height: 1, color: Color(0xFF393044)),
            SwitchListTile(
              key: const ValueKey('account-private'),
              value: _accountPrivate,
              activeThumbColor: _accent,
              title: Text('Profil privat', style: _titleStyle),
              subtitle: Text('Sembunyikan aktivitas profil di aplikasi',
                  style: _detailStyle),
              onChanged: (value) {
                setState(() => _accountPrivate = value);
                _prefs?.setAccountPrivate(value);
              },
            ),
          ]),
          const SizedBox(height: 12),
          _note('Nama tampilan dan preferensi profil tersimpan pada akunmu.'),
          if (widget.onLogout != null) ...[
            const SizedBox(height: 22),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                key: const ValueKey('logout-button'),
                onPressed: () async {
                  final shouldLogout = await showDialog<bool>(
                    context: context,
                    builder: (dialogContext) => AlertDialog(
                      backgroundColor: _surface,
                      title: const Text('Keluar dari akun?'),
                      content:
                          const Text('Kamu akan kembali ke halaman masuk.'),
                      actions: [
                        TextButton(
                          onPressed: () => Navigator.pop(dialogContext, false),
                          child: const Text('Batal'),
                        ),
                        TextButton(
                          onPressed: () => Navigator.pop(dialogContext, true),
                          child: const Text('Keluar'),
                        ),
                      ],
                    ),
                  );
                  if (shouldLogout == true && mounted) {
                    Navigator.of(context).pop();
                    widget.onLogout?.call();
                  }
                },
                icon: const Icon(Icons.logout_rounded),
                label: const Text('Keluar dari akun'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: const Color(0xFFFF9B9B),
                  side: const BorderSide(color: Color(0x66FF9B9B)),
                  padding: const EdgeInsets.symmetric(vertical: 14),
                ),
              ),
            ),
          ],
        ],
      );

  Future<void> _editDisplayName() async {
    var draft = _displayName;
    final name = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: _surface,
        title: const Text('Ubah nama tampilan',
            style: TextStyle(color: Colors.white)),
        content: TextFormField(
          initialValue: _displayName,
          autofocus: true,
          maxLength: 32,
          style: const TextStyle(color: Colors.white),
          onChanged: (value) => draft = value,
          decoration: const InputDecoration(hintText: 'Nama tampilan'),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Batal')),
          TextButton(
            onPressed: () => Navigator.pop(context, draft.trim()),
            child: const Text('Simpan'),
          ),
        ],
      ),
    );
    if (name != null && name.isNotEmpty && mounted) {
      setState(() => _displayName = name);
      final onChanged = widget.onDisplayNameChanged;
      if (onChanged != null) {
        try {
          await onChanged(name);
        } catch (error) {
          if (!mounted) return;
          ScaffoldMessenger.of(context)
              .showSnackBar(SnackBar(content: Text('$error')));
        }
      }
    }
  }

  Widget _premium() => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _intro(
              _isPro
                  ? 'Paket Pro aktif untuk akunmu.'
                  : 'Paket Free aktif. Uji coba Pro gratis selama 7 hari.',
              Icons.workspace_premium_outlined),
          const SizedBox(height: 18),
          _group([
            ListTile(
              key: const ValueKey('premium-status'),
              leading: Icon(
                _isPro
                    ? Icons.verified_rounded
                    : Icons.radio_button_unchecked_rounded,
                color: _isPro ? _accent : _mutedText,
              ),
              title: Text(_isPro ? 'Kitsune Pro' : 'Kitsune Free',
                  style: _titleStyle),
              subtitle: Text(
                _isPro
                    ? (widget.proUntil == null
                        ? 'Semua fitur Pro terbuka.'
                        : 'Aktif sampai ${_formatDate(widget.proUntil!)}')
                    : 'Fitur dasar tanpa biaya.',
                style: _detailStyle,
              ),
            ),
            const Divider(height: 1, color: Color(0xFF393044)),
            ListTile(
              leading: const Icon(Icons.block, color: _accent),
              title: Text('Tanpa iklan', style: _titleStyle),
              subtitle: Text(
                  _isPro ? 'Aktif di paketmu' : 'Tersedia di paket Pro',
                  style: _detailStyle),
            ),
            const Divider(height: 1, color: Color(0xFF393044)),
            ListTile(
              leading: const Icon(Icons.hd_outlined, color: _accent),
              title: Text('Kualitas hingga 1080p', style: _titleStyle),
              subtitle: Text(
                  _isPro ? 'Aktif di paketmu' : 'Tersedia di paket Pro',
                  style: _detailStyle),
            ),
            const Divider(height: 1, color: Color(0xFF393044)),
            ListTile(
              leading: const Icon(Icons.download_outlined, color: _accent),
              title: Text('Unduh untuk ditonton offline', style: _titleStyle),
              subtitle: Text(
                  _isPro ? 'Aktif di paketmu' : 'Tersedia di paket Pro',
                  style: _detailStyle),
            ),
          ]),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            child: _isPro
                ? OutlinedButton(
                    key: const ValueKey('premium-plan-action'),
                    onPressed: _planBusy ? null : () => _changePlan(false),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: const Color(0xFFFFB3C9),
                      side: const BorderSide(color: Color(0x66FFB3C9)),
                      padding: const EdgeInsets.symmetric(vertical: 13),
                    ),
                    child: _planBusy
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Text('Kembali ke paket Free'),
                  )
                : ElevatedButton(
                    key: const ValueKey('premium-plan-action'),
                    onPressed: _planBusy ? null : () => _changePlan(true),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _accent,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 13),
                    ),
                    child: _planBusy
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(
                                strokeWidth: 2, color: Colors.white),
                          )
                        : const Text('Mulai uji coba Pro 7 hari'),
                  ),
          ),
          const SizedBox(height: 12),
          _note(_isPro
              ? 'Uji coba ini tidak menagih pembayaran. Kembali ke Free kapan saja untuk mereset demo.'
              : 'Uji coba ini simulasi untuk demo aplikasi dan tidak menagih pembayaran.'),
        ],
      );

  Future<void> _changePlan(bool pro) async {
    final onChanged = widget.onPlanChanged;
    if (onChanged == null) {
      setState(() => _isPro = pro);
      return;
    }
    setState(() => _planBusy = true);
    try {
      await onChanged(pro);
      if (!mounted) return;
      setState(() {
        _isPro = pro;
        _planBusy = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            pro
                ? 'Kitsune Pro aktif. Selamat menonton!'
                : 'Paketmu kembali ke Free.',
          ),
        ),
      );
    } catch (error) {
      if (!mounted) return;
      setState(() => _planBusy = false);
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('$error')));
    }
  }

  static String _formatDate(DateTime date) {
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'Mei',
      'Jun',
      'Jul',
      'Agu',
      'Sep',
      'Okt',
      'Nov',
      'Des',
    ];
    return '${date.day} ${months[date.month - 1]} ${date.year}';
  }

  Widget _intro(String text, IconData icon) => Row(
        children: [
          Icon(icon, color: _accent, size: 23),
          const SizedBox(width: 11),
          Expanded(child: Text(text, style: _detailStyle)),
        ],
      );

  Widget _group(List<Widget> children) => Container(
        decoration: BoxDecoration(
          color: _surface,
          borderRadius: BorderRadius.circular(17),
        ),
        child: Material(
          color: Colors.transparent,
          borderRadius: BorderRadius.circular(17),
          child: Column(mainAxisSize: MainAxisSize.min, children: children),
        ),
      );

  Widget _note(String text) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4),
        child: Text(text, style: _detailStyle.copyWith(height: 1.45)),
      );

  TextStyle get _titleStyle => const TextStyle(
        color: Colors.white,
        fontSize: 14,
        fontWeight: FontWeight.w600,
      );

  TextStyle get _detailStyle => const TextStyle(
        color: _mutedText,
        fontSize: 12,
      );
}
