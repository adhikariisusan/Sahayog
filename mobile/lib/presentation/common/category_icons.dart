import 'package:flutter/material.dart';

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
