import '../models/models.dart';

class DeliveryQuote {
  final double charge;
  final double minOrder;
  final bool freeApplied;
  final double? freeAbove; // threshold for free delivery, if any
  const DeliveryQuote(this.charge, this.minOrder, this.freeApplied, [this.freeAbove]);
}

/// Resolve a value for [zoneId], walking up the area -> village -> building tree
/// until a zone that defines it is found.
T? _inherit<T>(String zoneId, List<Zone> zones, T? Function(Zone) pick) {
  final byId = {for (final z in zones) z.id: z};
  var cur = byId[zoneId];
  var guard = 0;
  while (cur != null && guard++ < 6) {
    final v = pick(cur);
    if (v != null) return v;
    cur = cur.parentId == null ? null : byId[cur.parentId];
  }
  return null;
}

/// Client-side preview only. The server recomputes this when the order is placed.
DeliveryQuote quoteDelivery({
  required String zoneId,
  required List<Zone> zones,
  required AppSettings settings,
  required double subtotal,
}) {
  final charge = (zoneId.isEmpty ? null : _inherit<double>(zoneId, zones, (z) => z.deliveryCharge)) ??
      settings.defaultDeliveryCharge;
  final minOrder = (zoneId.isEmpty ? null : _inherit<double>(zoneId, zones, (z) => z.minOrder)) ??
      settings.minOrder;
  final freeAbove = (zoneId.isEmpty ? null : _inherit<double>(zoneId, zones, (z) => z.freeAbove)) ??
      settings.freeDeliveryAbove;
  final free = freeAbove != null && freeAbove > 0 && subtotal >= freeAbove;
  return DeliveryQuote(free ? 0 : charge, minOrder, free, (freeAbove != null && freeAbove > 0) ? freeAbove : null);
}

/// Human readable path like "Sakhipur Sadar > Boro Para".
String zonePath(String zoneId, List<Zone> zones) {
  final byId = {for (final z in zones) z.id: z};
  final parts = <String>[];
  var cur = byId[zoneId];
  var guard = 0;
  while (cur != null && guard++ < 6) {
    parts.insert(0, cur.name);
    cur = cur.parentId == null ? null : byId[cur.parentId];
  }
  return parts.join(' › ');
}
