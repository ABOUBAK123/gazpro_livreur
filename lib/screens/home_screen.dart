import 'dart:async';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:flutter_ringtone_player/flutter_ringtone_player.dart';
import 'package:vibration/vibration.dart';
import '../core/constants.dart';
import '../core/api_service.dart';
import '../models/order.dart';
import 'token_screen.dart';

class HomeScreen extends StatefulWidget {
  final String token;
  final String name;
  const HomeScreen({super.key, required this.token, required this.name});
  @override State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with SingleTickerProviderStateMixin {
  late TabController _tabs;
  List<DeliveryOrder> _active  = [];
  List<DeliveryOrder> _history = [];
  bool _loading = true;
  String? _error;
  final Set<int> _knownIds = {};
  Timer? _pollTimer;
  bool _firstLoad = true;

  @override
  void initState() {
    super.initState();
    _tabs = TabController(length: 2, vsync: this);
    _load();
    // Polling toutes les 20 secondes
    _pollTimer = Timer.periodic(const Duration(seconds: 20), (_) => _poll());
  }

  @override
  void dispose() {
    _pollTimer?.cancel();
    _tabs.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() { _loading = true; _error = null; });
    try {
      final res = await ApiService.get('/livreur/${widget.token}');
      final newActive = (res['active'] as List? ?? []).map((j) => DeliveryOrder.fromJson(j)).toList();

      if (!_firstLoad) {
        final newIds = newActive.map((o) => o.id).toSet();
        final added  = newIds.difference(_knownIds);
        if (added.isNotEmpty) _notifyNewOrder(added.length);
      }
      _knownIds
        ..clear()
        ..addAll(newActive.map((o) => o.id));
      _firstLoad = false;

      setState(() {
        _active  = newActive;
        _history = (res['history'] as List? ?? []).map((j) => DeliveryOrder.fromJson(j)).toList();
      });
    } catch (e) {
      setState(() => _error = e.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _poll() async {
    if (!mounted) return;
    try {
      final res = await ApiService.get('/livreur/${widget.token}');
      final newActive = (res['active'] as List? ?? []).map((j) => DeliveryOrder.fromJson(j)).toList();
      final newIds    = newActive.map((o) => o.id).toSet();
      final added     = newIds.difference(_knownIds);

      if (added.isNotEmpty) {
        _notifyNewOrder(added.length);
        _knownIds.addAll(added);
        if (mounted) setState(() {
          _active  = newActive;
          _history = (res['history'] as List? ?? []).map((j) => DeliveryOrder.fromJson(j)).toList();
        });
      }

      // Retire les IDs terminés du tracker
      _knownIds.removeWhere((id) => !newIds.contains(id));
    } catch (_) {}
  }

  void _notifyNewOrder(int count) {
    // Son de notification système
    FlutterRingtonePlayer().playNotification();

    // Vibration longue
    Vibration.hasVibrator().then((has) {
      if (has == true) Vibration.vibrate(pattern: [0, 400, 200, 400]);
    });

    // Bannière dans l'app
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Row(children: [
          const Icon(Icons.notifications_active, color: Colors.white),
          const SizedBox(width: 10),
          Text('$count nouvelle${count > 1 ? "s" : ""} livraison${count > 1 ? "s" : ""} assignée${count > 1 ? "s" : ""} !',
              style: const TextStyle(fontWeight: FontWeight.bold)),
        ]),
        backgroundColor: kPrimary,
        duration: const Duration(seconds: 5),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ));
      // Basculer sur l'onglet "En cours"
      _tabs.animateTo(0);
    }
  }

  Future<void> _updateStatus(DeliveryOrder order, String status) async {
    try {
      await ApiService.patch(
        '/livreur/${widget.token}/commandes/${order.id}/statut',
        {'status': status},
      );
      await _load();
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString().replaceFirst('Exception: ', '')), backgroundColor: Colors.red),
      );
    }
  }

  Future<void> _logout() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('livreur_token');
    await prefs.remove('livreur_name');
    if (mounted) Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => const TokenScreen()));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: kSurface,
      appBar: AppBar(
        backgroundColor: kPrimary,
        foregroundColor: Colors.white,
        title: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('GazPro Livreur', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
          Text(widget.name, style: const TextStyle(fontSize: 12, color: Colors.white70)),
        ]),
        actions: [
          IconButton(icon: const Icon(Icons.refresh), onPressed: _load, tooltip: 'Actualiser'),
          PopupMenuButton<String>(
            icon: const Icon(Icons.more_vert),
            onSelected: (v) { if (v == 'logout') _logout(); },
            itemBuilder: (_) => [
              const PopupMenuItem(value: 'logout', child: Row(children: [
                Icon(Icons.logout, size: 18, color: Colors.red),
                SizedBox(width: 8),
                Text('Se déconnecter'),
              ])),
            ],
          ),
        ],
        bottom: TabBar(
          controller: _tabs,
          indicatorColor: kAccent,
          labelColor: Colors.white,
          unselectedLabelColor: Colors.white60,
          tabs: [
            Tab(text: 'En cours (${_active.length})'),
            Tab(text: 'Historique (${_history.length})'),
          ],
        ),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator(color: kPrimary))
          : _error != null
              ? _ErrorState(error: _error!, onRetry: _load)
              : TabBarView(controller: _tabs, children: [
                  _OrderList(orders: _active, token: widget.token, onRefresh: _load, onUpdateStatus: _updateStatus, active: true),
                  _OrderList(orders: _history, token: widget.token, onRefresh: _load, onUpdateStatus: _updateStatus, active: false),
                ]),
    );
  }
}

// ─── Orders list ──────────────────────────────────────────────────────────────

class _OrderList extends StatelessWidget {
  final List<DeliveryOrder> orders;
  final String token;
  final VoidCallback onRefresh;
  final Future<void> Function(DeliveryOrder, String) onUpdateStatus;
  final bool active;

  const _OrderList({
    required this.orders, required this.token, required this.onRefresh,
    required this.onUpdateStatus, required this.active,
  });

  @override
  Widget build(BuildContext context) {
    if (orders.isEmpty) {
      return Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
        Icon(active ? Icons.inbox_rounded : Icons.history_rounded, size: 64, color: Colors.black26),
        const SizedBox(height: 12),
        Text(active ? 'Aucune livraison en cours' : 'Aucun historique',
            style: const TextStyle(color: Colors.black45)),
        const SizedBox(height: 16),
        ElevatedButton.icon(
          onPressed: onRefresh,
          icon: const Icon(Icons.refresh),
          label: const Text('Actualiser'),
          style: ElevatedButton.styleFrom(backgroundColor: kPrimary, foregroundColor: Colors.white),
        ),
      ]));
    }

    return RefreshIndicator(
      onRefresh: () async => onRefresh(),
      color: kPrimary,
      child: ListView.builder(
        padding: const EdgeInsets.all(12),
        itemCount: orders.length,
        itemBuilder: (_, i) => _OrderCard(
          order: orders[i],
          onUpdateStatus: onUpdateStatus,
          active: active,
        ),
      ),
    );
  }
}

// ─── Order card ───────────────────────────────────────────────────────────────

class _OrderCard extends StatelessWidget {
  final DeliveryOrder order;
  final Future<void> Function(DeliveryOrder, String) onUpdateStatus;
  final bool active;

  const _OrderCard({required this.order, required this.onUpdateStatus, required this.active});

  Color _statusColor() => switch (order.status) {
    'en_route'  => kPrimary,
    'confirmed' => kWarning,
    'delivered' => kSuccess,
    'cancelled' => kDanger,
    _ => Colors.grey,
  };

  String _statusLabel() => switch (order.status) {
    'en_route'  => 'En route',
    'confirmed' => 'Confirmée',
    'delivered' => 'Livrée',
    'cancelled' => 'Annulée',
    _ => order.status,
  };

  @override
  Widget build(BuildContext context) {
    final fmt = NumberFormat('#,###', 'fr_FR');

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      elevation: 2,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        // Header
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          decoration: BoxDecoration(
            color: kPrimary.withOpacity(0.07),
            borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
          ),
          child: Row(children: [
            const Icon(Icons.storefront_outlined, size: 16, color: kPrimary),
            const SizedBox(width: 6),
            Expanded(child: Text(order.storeName, style: const TextStyle(fontWeight: FontWeight.bold, color: kPrimary))),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
              decoration: BoxDecoration(
                color: _statusColor().withOpacity(0.15),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Text(_statusLabel(), style: TextStyle(color: _statusColor(), fontSize: 11, fontWeight: FontWeight.bold)),
            ),
          ]),
        ),

        // Body
        Padding(
          padding: const EdgeInsets.all(14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            // Produit
            Row(children: [
              Container(
                width: 44, height: 44,
                decoration: BoxDecoration(color: kAccent.withOpacity(0.12), borderRadius: BorderRadius.circular(10)),
                child: const Icon(Icons.local_fire_department_rounded, color: kAccent, size: 24),
              ),
              const SizedBox(width: 10),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('${order.brand} ${order.weight}kg × ${order.quantity}',
                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                Text('${fmt.format(order.totalPrice)} ${order.currency}',
                    style: const TextStyle(color: kAccent, fontWeight: FontWeight.w600, fontSize: 13)),
              ])),
            ]),
            const Divider(height: 16),

            // Client
            _Row(icon: Icons.person_outlined, text: order.clientName),
            const SizedBox(height: 6),
            GestureDetector(
              onTap: () => launchUrl(Uri.parse('tel:${order.clientPhone}')),
              child: _Row(icon: Icons.phone_outlined, text: order.clientPhone, color: kPrimary),
            ),
            const SizedBox(height: 6),
            GestureDetector(
              onTap: () => launchUrl(Uri.parse(
                'https://www.google.com/maps/search/?api=1&query=${Uri.encodeComponent(order.clientAddress)}')),
              child: _Row(icon: Icons.location_on_outlined, text: order.clientAddress, color: Colors.blue.shade700),
            ),

            if (order.notes != null && order.notes!.isNotEmpty) ...[
              const SizedBox(height: 6),
              _Row(icon: Icons.note_outlined, text: order.notes!, color: Colors.grey),
            ],

            if (active) ...[
              const SizedBox(height: 14),
              _ActionButtons(order: order, onUpdateStatus: onUpdateStatus),
            ] else if (order.createdAt != null) ...[
              const SizedBox(height: 8),
              Text(DateFormat('dd/MM/yyyy HH:mm', 'fr_FR').format(order.createdAt!.toLocal()),
                  style: const TextStyle(color: Colors.grey, fontSize: 11)),
            ],
          ]),
        ),
      ]),
    );
  }
}

class _Row extends StatelessWidget {
  final IconData icon;
  final String text;
  final Color color;
  const _Row({required this.icon, required this.text, this.color = Colors.black87});

  @override
  Widget build(BuildContext context) => Row(children: [
    Icon(icon, size: 15, color: color),
    const SizedBox(width: 6),
    Expanded(child: Text(text, style: TextStyle(fontSize: 13, color: color))),
  ]);
}

class _ActionButtons extends StatefulWidget {
  final DeliveryOrder order;
  final Future<void> Function(DeliveryOrder, String) onUpdateStatus;
  const _ActionButtons({required this.order, required this.onUpdateStatus});
  @override State<_ActionButtons> createState() => _ActionButtonsState();
}

class _ActionButtonsState extends State<_ActionButtons> {
  bool _busy = false;

  Future<void> _tap(String status) async {
    setState(() => _busy = true);
    try { await widget.onUpdateStatus(widget.order, status); }
    finally { if (mounted) setState(() => _busy = false); }
  }

  @override
  Widget build(BuildContext context) {
    if (_busy) return const Center(child: SizedBox(width: 24, height: 24, child: CircularProgressIndicator(color: kPrimary, strokeWidth: 2)));

    return Row(children: [
      if (widget.order.status == 'confirmed') ...[
        Expanded(child: _Btn(label: 'Partir livrer', color: kPrimary, icon: Icons.directions_bike_rounded,
            onTap: () => _tap('en_route'))),
        const SizedBox(width: 8),
        _Btn(label: 'Annuler', color: kDanger, icon: Icons.cancel_outlined, onTap: () => _confirmCancel(context)),
      ] else if (widget.order.status == 'en_route') ...[
        Expanded(child: _Btn(label: 'Livré !', color: kSuccess, icon: Icons.check_circle_rounded,
            onTap: () => _tap('delivered'))),
        const SizedBox(width: 8),
        _Btn(label: 'Annuler', color: kDanger, icon: Icons.cancel_outlined, onTap: () => _confirmCancel(context)),
      ],
    ]);
  }

  void _confirmCancel(BuildContext context) {
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Annuler la livraison ?'),
        content: const Text('Cette action est irréversible.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Non')),
          ElevatedButton(
            onPressed: () { Navigator.pop(context); _tap('cancelled'); },
            style: ElevatedButton.styleFrom(backgroundColor: kDanger, foregroundColor: Colors.white),
            child: const Text('Oui, annuler'),
          ),
        ],
      ),
    );
  }
}

class _Btn extends StatelessWidget {
  final String label;
  final Color color;
  final IconData icon;
  final VoidCallback onTap;
  const _Btn({required this.label, required this.color, required this.icon, required this.onTap});

  @override
  Widget build(BuildContext context) => ElevatedButton.icon(
    onPressed: onTap,
    icon: Icon(icon, size: 16),
    label: Text(label, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
    style: ElevatedButton.styleFrom(
      backgroundColor: color, foregroundColor: Colors.white,
      padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 12),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
    ),
  );
}

class _ErrorState extends StatelessWidget {
  final String error;
  final VoidCallback onRetry;
  const _ErrorState({required this.error, required this.onRetry});

  @override
  Widget build(BuildContext context) => Center(child: Padding(
    padding: const EdgeInsets.all(24),
    child: Column(mainAxisSize: MainAxisSize.min, children: [
      const Icon(Icons.wifi_off_rounded, size: 64, color: Colors.black26),
      const SizedBox(height: 12),
      Text(error, textAlign: TextAlign.center, style: const TextStyle(color: Colors.black45)),
      const SizedBox(height: 20),
      ElevatedButton.icon(
        onPressed: onRetry,
        icon: const Icon(Icons.refresh),
        label: const Text('Réessayer'),
        style: ElevatedButton.styleFrom(backgroundColor: kPrimary, foregroundColor: Colors.white),
      ),
    ]),
  ));
}
