import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:url_launcher/url_launcher.dart';
import '../data/job_repository.dart';
import '../data/lowongan_dilihat_repository.dart';
import '../data/notifikasi_repository.dart';
import '../data/user_session.dart';
import '../models/job.dart';
import '../models/lamaran.dart';
import '../routes/app_routes.dart';
import '../services/location_service.dart';
import '../services/route_service.dart';

// Warna dari desain Figma
const _bg = Color(0xFFF9F9FF);
const _ink = Color(0xFF111C2D);
const _muted = Color(0xFF434655);
const _blue = Color(0xFF004AC6);
const _blueDark = Color(0xFF1D4ED8);
const _teal = Color(0xFF006058);
const _tealLight = Color(0xFF89F5E7);
const _tile = Color(0xFFF0F3FF);
const _chip = Color(0xFFE7EEFF);

class DetailScreen extends StatefulWidget {
  final Job item;

  const DetailScreen({super.key, required this.item});

  @override
  State<DetailScreen> createState() => _DetailScreenState();
}

class _DetailScreenState extends State<DetailScreen> {
  late Job _job;
  Job get item => _job;

  @override
  void initState() {
    super.initState();
    _job = widget.item;
    // FR-05: Dicatat otomatis saat pengguna membuka detail lowongan (PRD 2.5)
    final userId = UserSession().currentUserId;
    LowonganDilihatRepository().catatDilihat(
      userId: userId,
      jobId: item.id,
    );

    // Cek pengingat batas akhir jika lowongan ini ditutup dalam <= 24 jam
    WidgetsBinding.instance.addPostFrameCallback((_) {
      NotifikasiRepository().periksaPengingatBatasAkhir(
        userId: userId,
        semuaLowongan: [item],
      );
    });

    _loadFullJobDetail();
  }

  Future<void> _loadFullJobDetail() async {
    if (!UserSession().isApiAuthenticated) return;
    try {
      final detailed = await JobRepository().fetchJobDetail(_job.id);
      if (mounted && detailed != null) {
        setState(() {
          _job = detailed;
        });
      }
    } catch (_) {
      // Tetap gunakan data ringkasan yang sudah ada jika detail gagal dimuat
    }
  }

  Future<void> _lamarPekerjaan() async {
    // 1. Buka form pengajuan lamaran
    final lamaran = await Navigator.pushNamed<Lamaran>(
      context,
      AppRoutes.lamaranForm,
      arguments: item,
    );
    if (!mounted || lamaran == null) return; // pengguna membatalkan

    // 2. Buka layar status pengajuan sukses (FR-06 Feedback)
    final lihatStatus = await Navigator.pushNamed<bool>(
      context,
      AppRoutes.lamaranSukses,
      arguments: lamaran,
    );
    if (!mounted) return;

    // 3. Jika pengguna memilih "Lihat Status Lamaran", arahkan ke Detail Lamaran (FR-07)
    if (lihatStatus == true) {
      Navigator.pushNamed(
        context,
        AppRoutes.lamaranDetail,
        arguments: lamaran,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _bg,
      appBar: AppBar(
        backgroundColor: _bg,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 1,
        foregroundColor: _ink,
        title: const Text(
          'Detail',
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        children: [
          if (item.isClosingWithin24Hours) ...[
            _buildDeadlineWarning(),
            const SizedBox(height: 14),
          ],
          _buildHero(),
          const SizedBox(height: 16),
          if (item.benefits.isNotEmpty) ...[
            _buildBenefits(),
            const SizedBox(height: 16),
          ],
          _buildDescription(),
          const SizedBox(height: 16),
          if (item.requirements.isNotEmpty) ...[
            _buildRequirements(),
            const SizedBox(height: 16),
          ],
          _buildLocation(context),
          const SizedBox(height: 16),
          _buildContact(),
        ],
      ),
      bottomNavigationBar: _buildBottomBar(context),
    );
  }

  // ---------- FR-05: Peringatan Batas Akhir (< 24 Jam) ----------
  Widget _buildDeadlineWarning() {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF4E5),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFFFB74D), width: 1.5),
        boxShadow: const [
          BoxShadow(
            color: Color(0x14E65100),
            blurRadius: 10,
            offset: Offset(0, 3),
          ),
        ],
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: const Color(0xFFFF9800),
              borderRadius: BorderRadius.circular(10),
            ),
            child: const Icon(
              Icons.alarm,
              color: Colors.white,
              size: 20,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Text(
                      'Batas Lamaran Segera Berakhir!',
                      style: TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFFB76E00),
                      ),
                    ),
                    const Spacer(),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 2),
                      decoration: BoxDecoration(
                        color: const Color(0xFFE65100),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        item.remainingTimeString,
                        style: const TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  'Lowongan ini akan ditutup dalam kurun waktu 24 jam (${item.deadline}). Segera ajukan lamaran sebelum pendaftaran ditutup!',
                  style: const TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 12,
                    color: Color(0xFF663C00),
                    height: 1.35,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ---------- Hero ----------
  Widget _buildHero() {
    return _Card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Stack(
                clipBehavior: Clip.none,
                children: [
                  Container(
                    width: 56,
                    height: 56,
                    decoration: BoxDecoration(
                      color: _tile,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      item.company.isNotEmpty ? item.company[0] : '?',
                      style: const TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w700,
                        color: _blue,
                      ),
                    ),
                  ),
                  if (item.isVerified)
                    Positioned(
                      right: -4,
                      bottom: -4,
                      child: Container(
                        width: 18,
                        height: 18,
                        decoration: const BoxDecoration(
                          color: _teal,
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(Icons.check,
                            size: 11, color: Colors.white),
                      ),
                    ),
                ],
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          item.company,
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w600,
                            color: _ink,
                          ),
                        ),
                        if (item.isVerified)
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 8, vertical: 2),
                            decoration: BoxDecoration(
                              color: _tealLight,
                              borderRadius: BorderRadius.circular(99),
                            ),
                            child: const Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(Icons.verified,
                                    size: 11, color: Color(0xFF00201D)),
                                SizedBox(width: 4),
                                Text(
                                  'Terverifikasi',
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600,
                                    color: Color(0xFF00201D),
                                  ),
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        const Icon(Icons.place_outlined,
                            size: 13, color: _muted),
                        const SizedBox(width: 4),
                        Expanded(
                          child: Text(
                            item.locationName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 12, color: _muted),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Text(
            item.title,
            style: const TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w600,
              letterSpacing: -0.5,
              color: _ink,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            item.team,
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w500,
              color: _blueDark,
            ),
          ),
          if (item.tags.isNotEmpty) ...[
            const SizedBox(height: 16),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (var i = 0; i < item.tags.length; i++)
                  _TagChip(label: item.tags[i], highlight: i == 0),
              ],
            ),
          ],
          const SizedBox(height: 16),
          GridView.count(
            crossAxisCount: 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 10,
            crossAxisSpacing: 10,
            childAspectRatio: 2.55,
            children: [
              _MetaTile(
                icon: Icons.payments_outlined,
                iconColor: _blue,
                label: 'Uang Saku',
                value: item.allowance,
                valueColor: _teal,
              ),
              _MetaTile(
                icon: Icons.schedule,
                iconColor: _blueDark,
                label: 'Durasi',
                value: item.duration,
              ),
              _MetaTile(
                icon: Icons.work_outline,
                iconColor: _muted,
                label: 'Tipe Kerja',
                value: item.workType,
              ),
              _MetaTile(
                icon: Icons.event_outlined,
                iconColor: _muted,
                label: 'Batas Lamar',
                value: item.deadline,
              ),
            ],
          ),
        ],
      ),
    );
  }

  // ---------- Kompensasi & Manfaat ----------
  Widget _buildBenefits() {
    const colors = [_teal, _blue, _blueDark, Color(0xFF007B71)];
    const icons = [
      Icons.account_balance_wallet_outlined,
      Icons.school_outlined,
      Icons.workspace_premium_outlined,
      Icons.trending_up,
    ];
    return _Card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.card_giftcard, size: 18, color: _teal),
              const SizedBox(width: 8),
              const Expanded(child: _SectionTitle('Kompensasi & Manfaat')),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: _tealLight,
                  borderRadius: BorderRadius.circular(99),
                ),
                child: const Text(
                  'Dibayar',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w500,
                    color: _teal,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          for (var i = 0; i < item.benefits.length; i++) ...[
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: _tile,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(icons[i % icons.length],
                      size: 18, color: colors[i % colors.length]),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          item.benefits[i].title,
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: _ink,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          item.benefits[i].description,
                          style: const TextStyle(fontSize: 12, color: _muted),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            if (i != item.benefits.length - 1) const SizedBox(height: 10),
          ],
        ],
      ),
    );
  }

  // ---------- Deskripsi Pekerjaan ----------
  Widget _buildDescription() {
    return _Card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.description_outlined, size: 18, color: _blue),
              SizedBox(width: 8),
              _SectionTitle('Deskripsi Pekerjaan'),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            item.description,
            style: const TextStyle(fontSize: 14, height: 1.6, color: _muted),
          ),
          if (item.responsibilities.isNotEmpty) ...[
            const SizedBox(height: 16),
            for (var i = 0; i < item.responsibilities.length; i++)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: 20,
                      height: 20,
                      alignment: Alignment.center,
                      decoration: const BoxDecoration(
                        color: _chip,
                        shape: BoxShape.circle,
                      ),
                      child: Text(
                        '${i + 1}',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: _blue,
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        item.responsibilities[i],
                        style: const TextStyle(
                            fontSize: 14, height: 1.4, color: _ink),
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

  // ---------- Persyaratan ----------
  Widget _buildRequirements() {
    return _Card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.fact_check_outlined, size: 18, color: _blue),
              SizedBox(width: 8),
              _SectionTitle('Persyaratan Kualifikasi'),
            ],
          ),
          const SizedBox(height: 12),
          for (final req in item.requirements)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Padding(
                    padding: EdgeInsets.only(top: 2),
                    child: Icon(Icons.check_circle, size: 17, color: _teal),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      req,
                      style: const TextStyle(
                          fontSize: 14, height: 1.4, color: _ink),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  // ---------- Lokasi ----------
  Widget _buildLocation(BuildContext context) {
    return _Card(
      border: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.location_on_outlined, size: 20, color: _blue),
              const SizedBox(width: 8),
              const Expanded(child: _SectionTitle('Lokasi Tempat Kerja')),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: _chip,
                  borderRadius: BorderRadius.circular(99),
                  border: Border.all(color: _blue.withValues(alpha: 0.1)),
                ),
                child: Text(
                  item.workType,
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: _blue,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: _tile,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: const Color(0x4DC3C6D7)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 28,
                      height: 28,
                      decoration: BoxDecoration(
                        color: _blue.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Icon(
                        item.isRemote ? Icons.public : Icons.apartment,
                        size: 14,
                        color: _blue,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        item.locationName,
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                          color: Color(0xFF1E293B),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Padding(
                  padding: const EdgeInsets.only(left: 36),
                  child: Text(
                    item.address,
                    style: const TextStyle(
                      fontSize: 12,
                      height: 1.6,
                      color: Color(0xFF64748B),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          // Pratinjau peta interaktif (FR-04: Sistem menampilkan lokasi kerja pada peta)
          _InteractiveLocationMap(item: item),
        ],
      ),
    );
  }

  // ---------- Kontak ----------
  Widget _buildContact() {
    return _Card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.support_agent, size: 18, color: _blue),
              SizedBox(width: 8),
              _SectionTitle('Kontak & Narahubung'),
            ],
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: _tile,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Row(
              children: [
                const CircleAvatar(
                  radius: 22,
                  backgroundColor: Color(0xFFD8E3FB),
                  child: Icon(Icons.person, color: _blue),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        item.contactName,
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: _ink,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        item.contactEmail,
                        style:
                            const TextStyle(fontSize: 12, color: _blueDark),
                      ),
                    ],
                  ),
                ),
                const Icon(Icons.mail_outline, size: 17, color: _muted),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              const SizedBox(width: 4),
              const Icon(Icons.phone_outlined, size: 13, color: _teal),
              const SizedBox(width: 8),
              Text(
                item.contactPhone,
                style: const TextStyle(fontSize: 12, color: _muted),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // ---------- Bottom bar ----------
  Widget _buildBottomBar(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: _bg.withValues(alpha: 0.95),
        boxShadow: const [
          BoxShadow(
            color: Color(0x0F000000),
            blurRadius: 16,
            offset: Offset(0, -4),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: SizedBox(
            height: 48,
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: _lamarPekerjaan,
              style: FilledButton.styleFrom(
                backgroundColor: _blue,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12)),
              ),
              icon: const Icon(Icons.send, size: 14),
              iconAlignment: IconAlignment.end,
              label: const Text(
                'Lamar Sekarang',
                style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ================= Widget kecil pendukung =================

class _Card extends StatelessWidget {
  final Widget child;
  final bool border;
  const _Card({required this.child, this.border = false});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: border ? Border.all(color: const Color(0xFFE2E8F0)) : null,
        boxShadow: const [
          BoxShadow(
            color: Color(0x0D000000),
            blurRadius: 2,
            offset: Offset(0, 1),
          ),
        ],
      ),
      child: child,
    );
  }
}

class _SectionTitle extends StatelessWidget {
  final String text;
  const _SectionTitle(this.text);

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: const TextStyle(
        fontSize: 18,
        fontWeight: FontWeight.w600,
        color: _ink,
      ),
    );
  }
}

class _TagChip extends StatelessWidget {
  final String label;
  final bool highlight;
  const _TagChip({required this.label, this.highlight = false});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      decoration: BoxDecoration(
        color: _chip,
        borderRadius: BorderRadius.circular(99),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w600,
          letterSpacing: 0.22,
          color: highlight ? _blue : _muted,
        ),
      ),
    );
  }
}

class _MetaTile extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final String label;
  final String value;
  final Color valueColor;

  const _MetaTile({
    required this.icon,
    required this.iconColor,
    required this.label,
    required this.value,
    this.valueColor = _ink,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: _tile,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              color: _chip,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(icon, size: 16, color: iconColor),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: _muted,
                  ),
                ),
                Text(
                  value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: valueColor,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Widget Peta Interaktif Lokasi Kerja (FR-04):
/// - Kerja remote: hanya menampilkan posisi GPS pengguna saat ini di peta.
/// - Kerja dengan lokasi kantor: menampilkan posisi GPS pengguna, lokasi tempat kerja
///   dari database, jarak garis lurus (FR-04), serta rute dari posisi sekarang ke tempat kerja.
class _InteractiveLocationMap extends StatefulWidget {
  final Job item;

  const _InteractiveLocationMap({required this.item});

  @override
  State<_InteractiveLocationMap> createState() =>
      _InteractiveLocationMapState();
}

class _InteractiveLocationMapState extends State<_InteractiveLocationMap> {
  late final MapController _mapController;
  bool _mapReady = false;
  bool _showTooltip = true;
  double _currentZoom = 15.0;

  bool _isLoadingLocation = true;
  bool _isLoadingRoute = false;
  LocationResult? _locationResult;
  RouteResult? _routeResult;

  @override
  void initState() {
    super.initState();
    _mapController = MapController();
    _loadLocationAndRoute();
  }

  @override
  void didUpdateWidget(covariant _InteractiveLocationMap oldWidget) {
    super.didUpdateWidget(oldWidget);
    final coordsChanged = oldWidget.item.latitude != widget.item.latitude ||
        oldWidget.item.longitude != widget.item.longitude ||
        oldWidget.item.isRemote != widget.item.isRemote;
    if (coordsChanged) {
      if (widget.item.isRemote) {
        _routeResult = null;
        _isLoadingRoute = false;
        _fitCameraToContent();
      } else if (_userPosition != null) {
        _loadRoute(_userPosition!);
      } else {
        _fitCameraToContent();
      }
    }
  }

  @override
  void dispose() {
    _mapController.dispose();
    super.dispose();
  }

  LatLng? get _userPosition => _locationResult?.position;

  LatLng get _workplaceCoords =>
      LatLng(widget.item.latitude, widget.item.longitude);

  LatLng get _initialMapCenter {
    if (widget.item.isRemote) {
      return _userPosition ?? const LatLng(-0.9471, 100.4172);
    }
    return _workplaceCoords;
  }

  Future<void> _loadLocationAndRoute() async {
    setState(() {
      _isLoadingLocation = true;
      _routeResult = null;
    });

    final result = await LocationService().getCurrentPosition();
    if (!mounted) return;

    setState(() {
      _locationResult = result;
      _isLoadingLocation = false;
    });

    if (result.isSuccess && !widget.item.isRemote) {
      await _loadRoute(result.position!);
    } else {
      _fitCameraToContent();
    }
  }

  Future<void> _loadRoute(LatLng origin) async {
    setState(() => _isLoadingRoute = true);
    final route = await RouteService().fetchRoute(
      origin: origin,
      destination: _workplaceCoords,
    );
    if (!mounted) return;

    setState(() {
      _routeResult = route;
      _isLoadingRoute = false;
    });
    _fitCameraToContent();
  }

  void _fitCameraToContent() {
    if (!_mapReady) return;
    if (widget.item.isRemote) {
      if (_userPosition != null) {
        _currentZoom = 15.0;
        _mapController.move(_userPosition!, _currentZoom);
      }
      return;
    }

    final points = <LatLng>[
      _workplaceCoords,
      ?_userPosition,
      if (_routeResult != null) ..._routeResult!.points,
    ];

    if (points.length >= 2) {
      final bounds = LatLngBounds.fromPoints(points);
      _mapController.fitCamera(
        CameraFit.bounds(
          bounds: bounds,
          padding: const EdgeInsets.all(42),
          maxZoom: 16.5,
        ),
      );
      _currentZoom = _mapController.camera.zoom;
    } else {
      _currentZoom = 15.0;
      _mapController.move(_workplaceCoords, _currentZoom);
    }
  }

  void _zoomIn() {
    if (!_mapReady) return;
    _currentZoom = (_mapController.camera.zoom + 1).clamp(4.0, 18.0);
    _mapController.move(_mapController.camera.center, _currentZoom);
  }

  void _zoomOut() {
    if (!_mapReady) return;
    _currentZoom = (_mapController.camera.zoom - 1).clamp(4.0, 18.0);
    _mapController.move(_mapController.camera.center, _currentZoom);
  }

  void _recenter() {
    _fitCameraToContent();
  }

  Future<void> _handleGpsAction() async {
    final status = _locationResult?.status;
    if (status == LocationStatus.serviceDisabled) {
      await LocationService().openLocationSettings();
    } else if (status == LocationStatus.permissionDeniedForever) {
      await LocationService().openAppSettings();
    }
    await _loadLocationAndRoute();
  }

  Future<void> _openGoogleMaps() async {
    final jobLat = widget.item.latitude;
    final jobLng = widget.item.longitude;
    final userPos = _userPosition;

    final Uri uri;
    if (widget.item.isRemote && userPos != null) {
      uri = Uri.parse(
        'https://www.google.com/maps/search/?api=1&query=${userPos.latitude},${userPos.longitude}',
      );
    } else if (!widget.item.isRemote && userPos != null) {
      uri = Uri.parse(
        'https://www.google.com/maps/dir/?api=1&origin=${userPos.latitude},${userPos.longitude}&destination=$jobLat,$jobLng&travelmode=driving',
      );
    } else {
      uri = Uri.parse(
        'https://www.google.com/maps/search/?api=1&query=$jobLat,$jobLng',
      );
    }

    try {
      if (await canLaunchUrl(uri)) {
        await launchUrl(uri, mode: LaunchMode.externalApplication);
      } else {
        await launchUrl(uri);
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Membuka koordinat: $jobLat, $jobLng'),
          ),
        );
      }
    }
  }

  List<Widget> _buildMapLayers() {
    final userPos = _userPosition;
    final route = _routeResult;
    final isRemote = widget.item.isRemote;

    return [
      TileLayer(
        urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
        userAgentPackageName: 'id.ac.jobconnect.app',
      ),
      if (!isRemote && route != null && route.points.length >= 2)
        PolylineLayer(
          polylines: [
            Polyline(
              points: route.points,
              color: route.isRoadRoute ? _blue : _blue.withValues(alpha: 0.7),
              strokeWidth: 4.5,
              borderColor: Colors.white,
              borderStrokeWidth: 1.5,
              pattern: route.isRoadRoute
                  ? const StrokePattern.solid()
                  : StrokePattern.dashed(segments: const [8, 6]),
            ),
          ],
        ),
      MarkerLayer(
        markers: [
          if (userPos != null)
            Marker(
              point: userPos,
              width: 110,
              height: 80,
              alignment: Alignment.center,
              child: _buildUserGpsMarker(),
            ),
          if (!isRemote)
            Marker(
              point: _workplaceCoords,
              width: 160,
              height: 120,
              alignment: Alignment.center,
              child: _buildWorkplacePinWidget(),
            ),
        ],
      ),
    ];
  }

  void _openFullScreenMap() {
    final isRemote = widget.item.isRemote;
    final fullMapController = MapController();

    showDialog<void>(
      context: context,
      builder: (ctx) => Dialog.fullscreen(
        child: Scaffold(
          appBar: AppBar(
            title: Text(
              isRemote ? 'Posisi Anda (Kerja Remote)' : widget.item.locationName,
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
            ),
            backgroundColor: Colors.white,
            foregroundColor: _ink,
            elevation: 0.5,
            actions: [
              if (!isRemote || _userPosition != null)
                IconButton(
                  icon: const Icon(Icons.open_in_new, size: 20),
                  tooltip: 'Buka di Google Maps',
                  onPressed: _openGoogleMaps,
                ),
            ],
          ),
          body: Stack(
            children: [
              FlutterMap(
                mapController: fullMapController,
                options: MapOptions(
                  initialCenter: _initialMapCenter,
                  initialZoom: 15.0,
                  minZoom: 4.0,
                  maxZoom: 19.0,
                  onMapReady: () {
                    if (isRemote) {
                      if (_userPosition != null) {
                        fullMapController.move(_userPosition!, 15.5);
                      }
                      return;
                    }
                    final pts = <LatLng>[
                      _workplaceCoords,
                      ?_userPosition,
                      if (_routeResult != null) ..._routeResult!.points,
                    ];
                    if (pts.length >= 2) {
                      fullMapController.fitCamera(
                        CameraFit.bounds(
                          bounds: LatLngBounds.fromPoints(pts),
                          padding: const EdgeInsets.all(60),
                          maxZoom: 16.5,
                        ),
                      );
                    }
                  },
                ),
                children: _buildMapLayers(),
              ),
              Positioned(
                bottom: 24,
                left: 16,
                right: 16,
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(14),
                    boxShadow: const [
                      BoxShadow(
                        color: Colors.black12,
                        blurRadius: 10,
                        offset: Offset(0, 4),
                      ),
                    ],
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: _blue.withValues(alpha: 0.1),
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          isRemote ? Icons.my_location : Icons.place,
                          color: _blue,
                          size: 22,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              isRemote
                                  ? 'Posisi Anda Saat Ini'
                                  : widget.item.locationName,
                              style: const TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w700,
                                color: _ink,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              _fullScreenSubtitle(),
                              style: const TextStyle(
                                fontSize: 12,
                                color: _muted,
                              ),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                      ),
                      if (!isRemote) ...[
                        const SizedBox(width: 8),
                        FilledButton(
                          onPressed: _openGoogleMaps,
                          style: FilledButton.styleFrom(
                            backgroundColor: _blue,
                            padding: const EdgeInsets.symmetric(
                                horizontal: 12, vertical: 8),
                          ),
                          child: const Text('Rute', style: TextStyle(fontSize: 12)),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _fullScreenSubtitle() {
    if (widget.item.isRemote) {
      if (_userPosition != null) {
        return 'Kerja Remote • ${_userPosition!.latitude.toStringAsFixed(5)}, ${_userPosition!.longitude.toStringAsFixed(5)}';
      }
      return widget.item.address;
    }
    if (_routeResult != null) {
      final straight =
          RouteService.formatDistance(_routeResult!.straightLineMeters);
      if (_routeResult!.isRoadRoute &&
          _routeResult!.routeDistanceMeters != null &&
          _routeResult!.durationSeconds != null) {
        final road =
            RouteService.formatDistance(_routeResult!.routeDistanceMeters!);
        final dur = RouteService.formatDuration(_routeResult!.durationSeconds!);
        return 'Jarak lurus $straight • Rute $road (± $dur)';
      }
      return 'Jarak garis lurus: $straight';
    }
    return widget.item.address;
  }

  Widget _buildUserGpsMarker() {
    return Stack(
      alignment: Alignment.center,
      clipBehavior: Clip.none,
      children: [
        Stack(
          alignment: Alignment.center,
          children: [
            Container(
              width: 28,
              height: 28,
              decoration: BoxDecoration(
                color: _blue.withValues(alpha: 0.22),
                shape: BoxShape.circle,
              ),
            ),
            Container(
              width: 16,
              height: 16,
              decoration: BoxDecoration(
                color: _blue,
                shape: BoxShape.circle,
                border: Border.all(color: Colors.white, width: 2.5),
                boxShadow: const [
                  BoxShadow(
                    color: Colors.black26,
                    blurRadius: 4,
                    offset: Offset(0, 1),
                  ),
                ],
              ),
            ),
          ],
        ),
        Positioned(
          bottom: 56,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            decoration: BoxDecoration(
              color: _blue,
              borderRadius: BorderRadius.circular(6),
              boxShadow: const [
                BoxShadow(
                  color: Colors.black26,
                  blurRadius: 4,
                  offset: Offset(0, 1),
                ),
              ],
            ),
            child: const Text(
              'Posisi Anda',
              style: TextStyle(
                color: Colors.white,
                fontSize: 9,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildWorkplacePinWidget() {
    return GestureDetector(
      onTap: () => setState(() => _showTooltip = !_showTooltip),
      child: Stack(
        alignment: Alignment.center,
        clipBehavior: Clip.none,
        children: [
          Stack(
            alignment: Alignment.center,
            children: [
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  color: const Color(0xFFDC2626).withValues(alpha: 0.2),
                  shape: BoxShape.circle,
                ),
              ),
              Container(
                width: 26,
                height: 26,
                decoration: BoxDecoration(
                  color: const Color(0xFFDC2626),
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.white, width: 2),
                  boxShadow: const [
                    BoxShadow(
                      color: Colors.black26,
                      blurRadius: 4,
                      offset: Offset(0, 2),
                    ),
                  ],
                ),
                child: const Icon(
                  Icons.location_on,
                  size: 16,
                  color: Colors.white,
                ),
              ),
            ],
          ),
          if (_showTooltip)
            Positioned(
              bottom: 78,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 156),
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: _ink,
                    borderRadius: BorderRadius.circular(8),
                    boxShadow: const [
                      BoxShadow(
                        color: Colors.black26,
                        blurRadius: 6,
                        offset: Offset(0, 2),
                      ),
                    ],
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        widget.item.company,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      Text(
                        widget.item.locationName,
                        style: const TextStyle(
                          color: Color(0xFF89F5E7),
                          fontSize: 9,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _mapButton({
    required IconData icon,
    required String tooltip,
    required VoidCallback onTap,
  }) {
    return Material(
      color: Colors.white.withValues(alpha: 0.95),
      borderRadius: BorderRadius.circular(8),
      elevation: 2,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: Tooltip(
          message: tooltip,
          child: SizedBox(
            width: 32,
            height: 32,
            child: Icon(icon, size: 18, color: _ink),
          ),
        ),
      ),
    );
  }

  Widget _buildMapStatusBadge() {
    final isRemote = widget.item.isRemote;
    String text;
    IconData icon = Icons.near_me;

    if (_isLoadingLocation) {
      text = 'Mengambil posisi GPS saat ini...';
      icon = Icons.gps_fixed;
    } else if (isRemote) {
      text = _userPosition != null
          ? 'Kerja Remote • Posisi Anda saat ini'
          : 'Kerja Remote • GPS tidak aktif';
      icon = Icons.my_location;
    } else if (_isLoadingRoute) {
      text = 'Menghitung jarak & rute...';
      icon = Icons.alt_route;
    } else if (_routeResult != null) {
      final straight =
          RouteService.formatDistance(_routeResult!.straightLineMeters);
      text = 'Jarak lurus: $straight (GPS)';
      icon = Icons.straighten;
    } else {
      text = 'Aktifkan GPS untuk jarak & rute';
      icon = Icons.gps_off;
    }

    return GestureDetector(
      onTap: (!_isLoadingLocation && _userPosition == null)
          ? _handleGpsAction
          : null,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.95),
          borderRadius: BorderRadius.circular(6),
          boxShadow: const [
            BoxShadow(
              color: Colors.black12,
              blurRadius: 4,
              offset: Offset(0, 1),
            ),
          ],
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 12, color: _blue),
            const SizedBox(width: 4),
            Flexible(
              child: Text(
                text,
                style: const TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w600,
                  color: _ink,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildRouteInfoSummary() {
    if (widget.item.isRemote) {
      if (_userPosition != null) {
        return Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: _tile,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Row(
            children: [
              const Icon(Icons.my_location, size: 16, color: _blue),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Pekerjaan ini dilakukan secara remote. Peta hanya menampilkan posisi GPS Anda saat ini.',
                  style: const TextStyle(fontSize: 12, color: _muted),
                ),
              ),
            ],
          ),
        );
      }
      if (!_isLoadingLocation) {
        return _buildGpsWarningBanner(
          'Aktifkan GPS untuk menampilkan posisi Anda saat ini di peta.',
        );
      }
      return const SizedBox.shrink();
    }

    // Pekerjaan dengan tempat kerja fisik (rute + jarak garis lurus FR-04)
    if (_routeResult != null) {
      final straightText =
          RouteService.formatDistance(_routeResult!.straightLineMeters);
      final hasRoad = _routeResult!.isRoadRoute &&
          _routeResult!.routeDistanceMeters != null &&
          _routeResult!.durationSeconds != null;
      final roadText = hasRoad
          ? '${RouteService.formatDistance(_routeResult!.routeDistanceMeters!)} (± ${RouteService.formatDuration(_routeResult!.durationSeconds!)})'
          : 'Rute langsung';

      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: _tile,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: const Color(0x4DC3C6D7)),
        ),
        child: Row(
          children: [
            Expanded(
              child: _RouteStatItem(
                icon: Icons.straighten,
                label: 'Jarak Garis Lurus',
                value: straightText,
              ),
            ),
            Container(
              width: 1,
              height: 28,
              color: const Color(0xFFD5DCEB),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _RouteStatItem(
                icon: Icons.directions_outlined,
                label: 'Estimasi Rute',
                value: roadText,
              ),
            ),
          ],
        ),
      );
    }

    if (!_isLoadingLocation && _userPosition == null) {
      return _buildGpsWarningBanner(
        _locationResult?.message ??
            'Aktifkan izin lokasi GPS untuk melihat jarak garis lurus dan rute ke tempat kerja.',
      );
    }

    return const SizedBox.shrink();
  }

  Widget _buildGpsWarningBanner(String message) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF7ED),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0xFFFED7AA)),
      ),
      child: Row(
        children: [
          const Icon(Icons.location_off, size: 16, color: Color(0xFFC2410C)),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              message,
              style: const TextStyle(fontSize: 11.5, color: Color(0xFF9A3412)),
            ),
          ),
          TextButton(
            onPressed: _handleGpsAction,
            style: TextButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              minimumSize: Size.zero,
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            child: const Text(
              'Izinkan',
              style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isRemote = widget.item.isRemote;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Container Peta Interaktif
        Container(
          height: 220,
          width: double.infinity,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: const Color(0x66C3C6D7)),
          ),
          clipBehavior: Clip.antiAlias,
          child: Stack(
            children: [
              FlutterMap(
                mapController: _mapController,
                options: MapOptions(
                  initialCenter: _initialMapCenter,
                  initialZoom: _currentZoom,
                  minZoom: 4.0,
                  maxZoom: 18.0,
                  interactionOptions: const InteractionOptions(
                    flags: InteractiveFlag.all,
                  ),
                  onMapReady: () {
                    _mapReady = true;
                    _fitCameraToContent();
                  },
                ),
                children: _buildMapLayers(),
              ),
              // Overlay jika remote namun GPS belum tersedia
              if (isRemote && !_isLoadingLocation && _userPosition == null)
                Positioned.fill(
                  child: Container(
                    color: Colors.white.withValues(alpha: 0.86),
                    alignment: Alignment.center,
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.location_off_outlined,
                            size: 28, color: _blue),
                        const SizedBox(height: 8),
                        Text(
                          _locationResult?.message ??
                              'Lokasi GPS diperlukan untuk menampilkan posisi Anda saat ini.',
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w500,
                            color: _ink,
                          ),
                        ),
                        const SizedBox(height: 10),
                        FilledButton.icon(
                          onPressed: _handleGpsAction,
                          style: FilledButton.styleFrom(
                            backgroundColor: _blue,
                            padding: const EdgeInsets.symmetric(
                                horizontal: 14, vertical: 8),
                          ),
                          icon: const Icon(Icons.my_location, size: 15),
                          label: const Text(
                            'Aktifkan / Izinkan GPS',
                            style: TextStyle(fontSize: 12),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              // Tombol Kontrol Peta (Zoom & Recenter) di Kanan Atas
              Positioned(
                top: 8,
                right: 8,
                child: Column(
                  children: [
                    _mapButton(
                      icon: Icons.add,
                      tooltip: 'Perbesar',
                      onTap: _zoomIn,
                    ),
                    const SizedBox(height: 6),
                    _mapButton(
                      icon: Icons.remove,
                      tooltip: 'Perkecil',
                      onTap: _zoomOut,
                    ),
                    const SizedBox(height: 6),
                    _mapButton(
                      icon: Icons.my_location,
                      tooltip: isRemote
                          ? 'Pusatkan ke posisi Anda'
                          : 'Tampilkan seluruh rute',
                      onTap: _recenter,
                    ),
                  ],
                ),
              ),
              // Badge Jarak / Status GPS di Kiri Bawah
              Positioned(
                left: 8,
                bottom: 8,
                right: 88,
                child: Align(
                  alignment: Alignment.bottomLeft,
                  child: _buildMapStatusBadge(),
                ),
              ),
              // Tombol Buka Peta Penuh di Kanan Bawah
              Positioned(
                right: 8,
                bottom: 8,
                child: Material(
                  color: Colors.white.withValues(alpha: 0.95),
                  borderRadius: BorderRadius.circular(6),
                  elevation: 1,
                  child: InkWell(
                    onTap: _openFullScreenMap,
                    borderRadius: BorderRadius.circular(6),
                    child: const Padding(
                      padding:
                          EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.fullscreen, size: 14, color: _ink),
                          SizedBox(width: 2),
                          Text(
                            'Penuh',
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w600,
                              color: _ink,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        _buildRouteInfoSummary(),
        const SizedBox(height: 12),
        // Tombol aksi peta di bawah
        SizedBox(
          width: double.infinity,
          height: 42,
          child: OutlinedButton.icon(
            onPressed: isRemote ? _loadLocationAndRoute : _openGoogleMaps,
            style: OutlinedButton.styleFrom(
              foregroundColor: _blue,
              backgroundColor: _blue.withValues(alpha: 0.05),
              side: BorderSide(color: _blue.withValues(alpha: 0.2)),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10)),
            ),
            icon: Icon(
              isRemote ? Icons.refresh : Icons.directions,
              size: 16,
            ),
            label: Text(
              isRemote
                  ? 'Perbarui Posisi Saat Ini'
                  : 'Buka Rute di Google Maps',
              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
            ),
          ),
        ),
      ],
    );
  }
}

class _RouteStatItem extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;

  const _RouteStatItem({
    required this.icon,
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 15, color: _blue),
        const SizedBox(width: 6),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: const TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w500,
                  color: _muted,
                ),
              ),
              Text(
                value,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: _ink,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}