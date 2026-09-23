import 'package:flutter/material.dart';
import 'package:sahayog_mobile/core/theme/app_colors.dart';

/// Maps a category slug (or its top-level ancestor) to a representative
/// Material icon. Purely presentational — the backend has no icon field,
/// so this is the one place that association lives, rather than scattering
/// slug string-matching across screens.
IconData iconForCategorySlug(String slug) {
  switch (slug) {
    case 'house_help':
    case 'cooking':
    case 'dish_washing':
      return Icons.soup_kitchen_outlined;
    case 'clothes_washing':
      return Icons.local_laundry_service_outlined;
    case 'house_cleaning':
    case 'one_bhk':
    case 'two_bhk':
    case 'three_bhk':
      return Icons.cleaning_services_outlined;
    case 'house_shifting':
    case 'small_shift':
    case 'medium_shift':
    case 'large_shift':
      return Icons.local_shipping_outlined;
    case 'electrical':
    case 'lighting':
    case 'switch_repair':
    case 'fan_repair':
    case 'wiring':
    case 'power_outlet':
    case 'appliance_electrical_repair':
      return Icons.electrical_services_outlined;
    case 'plumbing':
    case 'leak_repair':
    case 'pipe_repair':
    case 'tap_repair':
    case 'sink_repair':
    case 'toilet_repair':
    case 'water_heater_install':
    case 'drainage':
      return Icons.plumbing_outlined;
    case 'carpentry':
    case 'furniture_repair':
    case 'furniture_assembly':
    case 'door_repair':
    case 'cabinet_repair':
    case 'shelf_installation':
      return Icons.carpenter_outlined;
    case 'painting':
    case 'single_room_painting':
    case 'multiple_rooms_painting':
    case 'full_house_painting':
    case 'touch_up_painting':
      return Icons.format_paint_outlined;
    case 'appliance_repair':
    case 'washing_machine_repair':
    case 'refrigerator_repair':
    case 'microwave_repair':
    case 'air_conditioner_repair':
    case 'water_heater_repair':
      return Icons.build_circle_outlined;
    case 'moving_and_delivery':
    case 'small_item_move':
    case 'furniture_move':
    case 'local_delivery':
    case 'pickup_and_drop':
    case 'loading_and_unloading':
      return Icons.local_shipping_outlined;
    case 'beauty_and_personal_care':
    case 'haircut':
    case 'makeup':
    case 'home_salon':
      return Icons.content_cut_outlined;
    case 'tutoring':
    case 'school_subject':
    case 'language':
    case 'computer':
    case 'music':
      return Icons.school_outlined;
    case 'gardening':
    case 'garden_cleaning':
    case 'plant_care':
    case 'landscaping':
      return Icons.yard_outlined;
    case 'pest_control':
    case 'insect_control':
    case 'rodent_control':
    case 'termite_control':
      return Icons.pest_control_outlined;
    default:
      return Icons.handyman_outlined;
  }
}

/// A per-category-group accent, so a grid or rail of a dozen-plus
/// categories is scannable by color rather than requiring every icon to be
/// read individually. Every category previously rendered in the exact same
/// `primarySoft`/`primary` tint (see `CategoryGlyph`) regardless of trade —
/// the icon glyph was the only differentiator.
///
/// Reuses the app's existing accent tokens (`info`, `coin`, `verified`,
/// `premium`) where the association is intuitive (electrical -> the coin
/// amber reads as "energy", plumbing -> verified's teal reads as "water"),
/// plus two additions scoped to this concern alone — see
/// `SahayogColors.categoryTerracotta`/`categoryRose`. Deliberately not one
/// unique hue per group: a dozen-plus distinct colors would read as
/// chaotic rather than scannable, so related trades intentionally share a
/// tint (house_shifting/appliance_repair/moving_and_delivery are all
/// "logistics/mechanical", for instance).
Color categoryAccentColorFor(BuildContext context, String slug) {
  final c = context.colors;
  switch (slug) {
    case 'house_help':
    case 'cooking':
    case 'dish_washing':
    case 'clothes_washing':
    case 'house_cleaning':
    case 'one_bhk':
    case 'two_bhk':
    case 'three_bhk':
      return c.primary;
    case 'house_shifting':
    case 'small_shift':
    case 'medium_shift':
    case 'large_shift':
    case 'appliance_repair':
    case 'washing_machine_repair':
    case 'refrigerator_repair':
    case 'microwave_repair':
    case 'air_conditioner_repair':
    case 'water_heater_repair':
    case 'moving_and_delivery':
    case 'small_item_move':
    case 'furniture_move':
    case 'local_delivery':
    case 'pickup_and_drop':
    case 'loading_and_unloading':
      return c.info;
    case 'electrical':
    case 'lighting':
    case 'switch_repair':
    case 'fan_repair':
    case 'wiring':
    case 'power_outlet':
    case 'appliance_electrical_repair':
      return c.coin;
    case 'plumbing':
    case 'leak_repair':
    case 'pipe_repair':
    case 'tap_repair':
    case 'sink_repair':
    case 'toilet_repair':
    case 'water_heater_install':
    case 'drainage':
    case 'pest_control':
    case 'insect_control':
    case 'rodent_control':
    case 'termite_control':
      return c.verified;
    case 'carpentry':
    case 'furniture_repair':
    case 'furniture_assembly':
    case 'door_repair':
    case 'cabinet_repair':
    case 'shelf_installation':
    case 'gardening':
    case 'garden_cleaning':
    case 'plant_care':
    case 'landscaping':
      return c.categoryTerracotta;
    case 'painting':
    case 'single_room_painting':
    case 'multiple_rooms_painting':
    case 'full_house_painting':
    case 'touch_up_painting':
    case 'tutoring':
    case 'school_subject':
    case 'language':
    case 'computer':
    case 'music':
      return c.premium;
    case 'beauty_and_personal_care':
    case 'haircut':
    case 'makeup':
    case 'home_salon':
      return c.categoryRose;
    default:
      return c.primary;
  }
}
