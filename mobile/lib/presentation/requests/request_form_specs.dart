/// One guided question in a category-specific request form. The backend
/// `Job` model deliberately has no per-category columns (see
/// bid_service/job_attachment_service docstrings from the categories
/// work) — every answer here is composed into the plain `description`
/// string the API already accepts, rather than requiring a schema change
/// per category.
class RequestQuestion {
  const RequestQuestion({required this.key, required this.label, this.choices, this.isNumeric = false});

  final String key;
  final String label;

  /// Non-null renders as choice chips instead of a free-text field.
  final List<String>? choices;
  final bool isNumeric;
}

class RequestFormSpec {
  const RequestFormSpec({required this.questions, required this.titleTemplate});

  final List<RequestQuestion> questions;

  /// e.g. "Cooking request" — combined with the category name so every
  /// generated title reads naturally without per-category copy.
  final String titleTemplate;
}

const _whenQuestion = RequestQuestion(
  key: 'when',
  label: 'When do you need it?',
  choices: ['Today', 'Tomorrow', 'This week', 'Flexible'],
);

final Map<String, RequestFormSpec> _specsBySlug = {
  'cooking': const RequestFormSpec(
    questions: [
      RequestQuestion(key: 'people', label: 'How many people?', isNumeric: true),
      RequestQuestion(key: 'meals', label: 'How many meals?', isNumeric: true),
      _whenQuestion,
      RequestQuestion(key: 'notes', label: 'Food or dietary requirements'),
    ],
    titleTemplate: 'Cooking request',
  ),
  'dish_washing': const RequestFormSpec(
    questions: [
      RequestQuestion(key: 'people', label: 'Household size', isNumeric: true),
      RequestQuestion(
        key: 'amount',
        label: 'Approximate amount of dishes',
        choices: ['Small', 'Medium', 'Large'],
      ),
      RequestQuestion(key: 'recurring', label: 'One-time or recurring?', choices: ['One-time', 'Recurring']),
      _whenQuestion,
    ],
    titleTemplate: 'Dish washing request',
  ),
  'clothes_washing': const RequestFormSpec(
    questions: [
      RequestQuestion(
        key: 'quantity',
        label: 'Approximate quantity',
        choices: ['Small load', 'Medium load', 'Large load'],
      ),
      RequestQuestion(
        key: 'method',
        label: 'Wash method',
        choices: ['Hand wash', 'Machine wash', 'No preference'],
      ),
      _whenQuestion,
    ],
    titleTemplate: 'Clothes washing request',
  ),
  'house_shifting': _shiftingSpec,
  'small_shift': _shiftingSpec,
  'medium_shift': _shiftingSpec,
  'large_shift': _shiftingSpec,
  'electrical': _issueSpec,
  'plumbing': _issueSpec,
  'carpentry': _issueSpec,
  'appliance_repair': _issueSpec,
};

const _shiftingSpec = RequestFormSpec(
  questions: [
    RequestQuestion(key: 'pickup', label: 'Pickup location'),
    RequestQuestion(key: 'destination', label: 'Destination'),
    _whenQuestion,
    RequestQuestion(key: 'notes', label: 'What needs to be moved?'),
  ],
  titleTemplate: 'House shifting request',
);

const _issueSpec = RequestFormSpec(
  questions: [
    RequestQuestion(key: 'notes', label: 'Describe the issue'),
    _whenQuestion,
  ],
  titleTemplate: 'Repair request',
);

const _cleaningSpec = RequestFormSpec(
  questions: [
    RequestQuestion(
      key: 'type',
      label: 'Type of cleaning',
      choices: ['Standard', 'Deep clean', 'Kitchen only', 'Bathroom only'],
    ),
    _whenQuestion,
    RequestQuestion(key: 'notes', label: 'Anything specific we should know?'),
  ],
  titleTemplate: 'House cleaning request',
);

const _genericSpec = RequestFormSpec(
  questions: [
    RequestQuestion(key: 'notes', label: 'Describe what you need'),
    _whenQuestion,
  ],
  titleTemplate: 'Service request',
);

/// Looks up a form by the selected leaf category's own slug first (so
/// e.g. "one_bhk" gets the cleaning-shaped form), then a small set of
/// parent-family slugs, before falling back to the generic form — new
/// categories work automatically without code changes.
RequestFormSpec formSpecForCategory({required String slug, String? parentSlug}) {
  if (slug == 'one_bhk' || slug == 'two_bhk' || slug == 'three_bhk' || slug == 'house_cleaning') {
    return _cleaningSpec;
  }
  return _specsBySlug[slug] ?? _specsBySlug[parentSlug] ?? _genericSpec;
}
