import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import '../../widgets/osm_map.dart';

import '../../core/config.dart';
import '../../core/delivery.dart';
import '../../core/i18n.dart';
import '../../core/theme.dart';
import '../../core/utils.dart';
import '../../models/models.dart';
import '../../providers.dart';
import '../../widgets/common.dart';

CollectionReference<Map<String, dynamic>> _col() => FirebaseFirestore.instance
    .collection('users')
    .doc(FirebaseAuth.instance.currentUser!.uid)
    .collection('addresses');

/// List of saved addresses. With [pick] = true, tapping a card returns it to the caller.
class AddressListScreen extends ConsumerWidget {
  final bool pick;
  const AddressListScreen({super.key, this.pick = false});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final addrs = ref.watch(addressesProvider);
    final zones = ref.watch(zonesProvider).valueOrNull ?? [];
    return Scaffold(
      appBar: AppBar(title: Text(pick ? t('Select delivery address') : t('My Addresses'))),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: AppColors.green,
        foregroundColor: Colors.white,
        onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const AddressEditScreen())),
        icon: const Icon(Icons.add),
        label: Text(t('Add address')),
      ),
      body: addrs.when(
        loading: () => const Loading(),
        error: (e, _) => ErrorState(error: e, onRetry: () => ref.invalidate(addressesProvider)),
        data: (list) => list.isEmpty
            ? EmptyState(icon: Icons.location_off_outlined, message: t('No saved addresses'))
            : ListView.separated(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 100),
                itemCount: list.length,
                separatorBuilder: (_, __) => const SizedBox(height: 10),
                itemBuilder: (_, i) {
                  final a = list[i];
                  final q = a.zoneId.isNotEmpty ? zonePath(a.zoneId, zones) : '';
                  return CardBox(
                    onTap: () {
                      ref.read(selectedAddressIdProvider.notifier).state = a.id;
                      if (pick) Navigator.pop(context, a);
                    },
                    child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Icon(a.label == 'Work' ? Icons.work_outline : Icons.home_outlined, color: AppColors.green),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Row(children: [
                            Text(t(a.label), style: const TextStyle(fontWeight: FontWeight.w800)),
                            const SizedBox(width: 8),
                            if (a.isDefault) Pill(t('Default')),
                            if (a.lat != null) ...[
                              const SizedBox(width: 6),
                              const Icon(Icons.pin_drop, size: 16, color: AppColors.orange),
                            ],
                          ]),
                          const SizedBox(height: 3),
                          Text(a.full.isNotEmpty ? a.full : q, style: const TextStyle(color: AppColors.muted)),
                          if (a.phone.isNotEmpty) Text(digits(a.phone), style: const TextStyle(color: AppColors.muted, fontSize: 12.5)),
                        ]),
                      ),
                      PopupMenuButton<String>(
                        onSelected: (v) async {
                          if (v == 'edit') {
                            Navigator.of(context).push(MaterialPageRoute(builder: (_) => AddressEditScreen(existing: a)));
                          } else if (v == 'default') {
                            final batch = FirebaseFirestore.instance.batch();
                            for (final o in list) {
                              batch.update(_col().doc(o.id), {'isDefault': o.id == a.id});
                            }
                            await batch.commit();
                          } else if (v == 'delete') {
                            if (await confirm(context, t('Delete this address?'))) {
                              await _col().doc(a.id).delete();
                            }
                          }
                        },
                        itemBuilder: (_) => [
                          PopupMenuItem(value: 'edit', child: Text(t('Edit'))),
                          PopupMenuItem(value: 'default', child: Text(t('Set as default'))),
                          PopupMenuItem(value: 'delete', child: Text(t('Delete'))),
                        ],
                      ),
                    ]),
                  );
                },
              ),
      ),
    );
  }
}

const _otherKey = '__other__';

class AddressEditScreen extends ConsumerStatefulWidget {
  final AddressModel? existing;
  const AddressEditScreen({super.key, this.existing});
  @override
  ConsumerState<AddressEditScreen> createState() => _AddressEditScreenState();
}

class _AddressEditScreenState extends ConsumerState<AddressEditScreen> {
  final _form = GlobalKey<FormState>();
  final _line = TextEditingController();
  final _phone = TextEditingController();
  // custom text for each of 3 levels
  final _custom = [TextEditingController(), TextEditingController(), TextEditingController()];
  // selected zone id per level (null = nothing, _otherKey = typed)
  final List<String?> _sel = [null, null, null];
  String _label = 'Home address';
  LatLng? _pin;
  bool _busy = false, _init = false;

  @override
  void dispose() {
    for (final c in _custom) {
      c.dispose();
    }
    _line.dispose();
    _phone.dispose();
    super.dispose();
  }

  void _initFrom(List<Zone> zones) {
    if (_init) return;
    _init = true;
    final a = widget.existing;
    final me = ref.read(userDocProvider).valueOrNull;
    if (a == null) {
      _phone.text = (me?['phone'] ?? '').toString();
      return;
    }
    _label = a.label;
    _line.text = a.line;
    _phone.text = a.phone;
    if (a.lat != null && a.lng != null) _pin = LatLng(a.lat!, a.lng!);
    // rebuild chain from zoneId
    final byId = {for (final z in zones) z.id: z};
    final chain = <String>[];
    var cur = byId[a.zoneId];
    var guard = 0;
    while (cur != null && guard++ < 4) {
      chain.insert(0, cur.id);
      cur = cur.parentId == null ? null : byId[cur.parentId];
    }
    for (var i = 0; i < chain.length && i < 3; i++) {
      _sel[i] = chain[i];
    }
    if (a.zoneId.isEmpty) {
      _sel[0] = _otherKey;
      _custom[0].text = a.zoneText;
    }
  }

  List<Zone> _options(List<Zone> zones, int level) {
    if (level == 0) return zones.where((z) => z.parentId == null).toList();
    final parent = _sel[level - 1];
    if (parent == null || parent == _otherKey) return [];
    return zones.where((z) => z.parentId == parent).toList();
  }

  Future<void> _pickOnMap() async {
    final r = await Navigator.of(context).push<LatLng>(MaterialPageRoute(builder: (_) => MapPickerScreen(initial: _pin)));
    if (r != null) setState(() => _pin = r);
  }

  Future<void> _save(List<Zone> zones) async {
    if (!_form.currentState!.validate()) return;
    if (_sel[0] == null) {
      toast(context, t('Select area'), error: true);
      return;
    }
    // Deepest real zone + readable text of the whole path.
    String zoneId = '';
    final names = <String>[];
    final byId = {for (final z in zones) z.id: z};
    for (var i = 0; i < 3; i++) {
      final s = _sel[i];
      if (s == null) break;
      if (s == _otherKey) {
        final txt = _custom[i].text.trim();
        if (txt.isNotEmpty) names.add(txt);
        break;
      }
      zoneId = s;
      names.add(byId[s]?.name ?? '');
    }
    setState(() => _busy = true);
    try {
      final existingList = ref.read(addressesProvider).valueOrNull ?? [];
      final model = AddressModel(
        id: widget.existing?.id ?? '',
        label: _label,
        zoneId: zoneId,
        zoneText: names.where((e) => e.isNotEmpty).join(', '),
        line: _line.text.trim(),
        phone: normalizePhone(_phone.text)!,
        lat: _pin?.latitude,
        lng: _pin?.longitude,
        isDefault: widget.existing?.isDefault ?? existingList.isEmpty,
      );
      if (widget.existing == null) {
        await _col().add(model.toMap());
      } else {
        await _col().doc(widget.existing!.id).update(model.toMap());
      }
      if (mounted) {
        toast(context, t('Saved'));
        Navigator.pop(context);
      }
    } catch (_) {
      if (mounted) toast(context, t('Something went wrong. Please try again.'), error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _level(int level, List<Zone> zones, String title) {
    final opts = _options(zones, level);
    final parentOk = level == 0 || (_sel[level - 1] != null && _sel[level - 1] != _otherKey);
    if (!parentOk) return const SizedBox();
    // Hide deeper levels when no children exist and nothing typed.
    if (level > 0 && opts.isEmpty && _sel[level] == null) {
      return const SizedBox();
    }
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(children: [
        DropdownButtonFormField<String>(
          value: _sel[level],
          isExpanded: true,
          decoration: InputDecoration(labelText: title),
          items: [
            for (final z in opts) DropdownMenuItem(value: z.id, child: Text(z.name)),
            DropdownMenuItem(value: _otherKey, child: Text(t('Other area (custom)'))),
          ],
          onChanged: (v) => setState(() {
            _sel[level] = v;
            for (var i = level + 1; i < 3; i++) {
              _sel[i] = null;
              _custom[i].clear();
            }
          }),
        ),
        if (_sel[level] == _otherKey) ...[
          const SizedBox(height: 8),
          Field(controller: _custom[level], label: t('Or type your own'), icon: Icons.edit_location_alt_outlined),
        ],
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final zonesAsync = ref.watch(zonesProvider);
    return Scaffold(
      appBar: AppBar(title: Text(widget.existing == null ? t('Add address') : t('Edit address'))),
      body: zonesAsync.when(
        loading: () => const Loading(),
        error: (e, _) => ErrorState(error: e, onRetry: () => ref.invalidate(zonesProvider)),
        data: (zones) {
          _initFrom(zones);
          return Form(
            key: _form,
            child: ListView(padding: const EdgeInsets.all(16), children: [
              Wrap(spacing: 8, children: [
                for (final l in ['Home address', 'Work', 'Other'])
                  ChoiceChip(
                    label: Text(t(l)),
                    selected: _label == l,
                    selectedColor: AppColors.greenLight,
                    onSelected: (_) => setState(() => _label = l),
                  ),
              ]),
              const SizedBox(height: 16),
              _level(0, zones, t('Area')),
              _level(1, zones, t('Village / Para')),
              _level(2, zones, t('Building / Landmark')),
              Field(
                controller: _line,
                label: t('House, road, details'),
                icon: Icons.home_work_outlined,
                maxLines: 2,
                validator: requiredValidator,
              ),
              const SizedBox(height: 12),
              Field(
                controller: _phone,
                label: t('Contact phone'),
                icon: Icons.phone_outlined,
                keyboard: TextInputType.phone,
                validator: (v) => normalizePhone(v ?? '') == null ? t('Enter a valid phone number (01XXXXXXXXX)') : null,
              ),
              const SizedBox(height: 16),
              OutlinedButton.icon(
                onPressed: _pickOnMap,
                icon: Icon(_pin == null ? Icons.map_outlined : Icons.check_circle, color: AppColors.green),
                label: Text(_pin == null ? t('Pick on map (optional)') : t('Location selected')),
              ),
              const SizedBox(height: 22),
              ElevatedButton(onPressed: _busy ? null : () => _save(zones), child: Text(t('Save'))),
            ]),
          );
        },
      ),
    );
  }
}

/// Fixed centre pin; the user moves the map under it. Skippable.
class MapPickerScreen extends StatefulWidget {
  final LatLng? initial;
  const MapPickerScreen({super.key, this.initial});
  @override
  State<MapPickerScreen> createState() => _MapPickerScreenState();
}

class _MapPickerScreenState extends State<MapPickerScreen> {
  late LatLng _center = widget.initial ?? const LatLng(AppConfig.defaultLat, AppConfig.defaultLng);
  final MapController _ctl = MapController();

  Future<void> _myLocation() async {
    try {
      var perm = await Geolocator.checkPermission();
      if (perm == LocationPermission.denied) perm = await Geolocator.requestPermission();
      if (perm == LocationPermission.denied || perm == LocationPermission.deniedForever) return;
      final pos = await Geolocator.getCurrentPosition();
      final ll = LatLng(pos.latitude, pos.longitude);
      _center = ll;
      _ctl.move(ll, 17);
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(t('Pick on map (optional)'))),
        body: Stack(children: [
          FlutterMap(
            mapController: _ctl,
            options: MapOptions(
              initialCenter: _center,
              initialZoom: widget.initial == null ? 14 : 17,
              onPositionChanged: (pos, _) => _center = pos.center,
            ),
            children: [osmTiles()],
          ),
          osmAttribution(),
          const IgnorePointer(
            child: Center(child: Padding(padding: EdgeInsets.only(bottom: 36), child: Icon(Icons.location_on, size: 48, color: AppColors.red))),
          ),
          Positioned(
            top: 12,
            left: 16,
            right: 16,
            child: Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12)),
              child: Text(t('Move the map to set your location'), textAlign: TextAlign.center),
            ),
          ),
          Positioned(
            right: 16,
            bottom: 100,
            child: FloatingActionButton.small(
              heroTag: 'loc',
              backgroundColor: Colors.white,
              onPressed: _myLocation,
              child: const Icon(Icons.my_location, color: AppColors.green),
            ),
          ),
          Positioned(
            left: 16,
            right: 16,
            bottom: 24,
            child: ElevatedButton(
              onPressed: () => Navigator.pop(context, _center),
              child: Text(t('Use this location')),
            ),
          ),
        ]),
      );
}
