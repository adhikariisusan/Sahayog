/// One guided question in a category-specific request form. The backend
/// `Job` model deliberately has no per-category columns — every answer here
/// is composed into the plain `description` string the API already accepts,
/// rather than requiring a schema change per category.
///
/// Every [label] has to say WHO or WHAT it is about, not just name a
/// quantity. "How many people?" on a cooking request is the clearest
/// example of the failure: it reads equally as "how many mouths to feed"
/// and "how many cooks do you want", and the two answers differ by an order
/// of magnitude. Where a number could be misread, [unitHint] spells out
/// what is being counted, and [helpText] carries anything else the person
/// needs before answering.
class RequestQuestion {
  const RequestQuestion({
    required this.key,
    required this.label,
    this.choices,
    this.isNumeric = false,
    this.unitHint,
    this.helpText,
  });

  final String key;
  final String label;

  /// Non-null renders as choice chips instead of a free-text field.
  final List<String>? choices;
  final bool isNumeric;

  /// Placeholder text naming the unit, e.g. "Number of people eating".
  final String? unitHint;

  /// A short clarifying line under the field.
  final String? helpText;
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
  label: 'When do you need this done?',
  choices: ['Today', 'Tomorrow', 'This week', "I'm flexible"],
);

final Map<String, RequestFormSpec> _specsBySlug = {
  'cooking': const RequestFormSpec(
    questions: [
      RequestQuestion(
        key: 'people',
        // Was "How many people?" — which could equally have meant how many
        // cooks to send.
        label: 'How many people are you cooking for?',
        unitHint: 'Number of people eating',
        helpText: 'The number of people to be served, not the number of cooks.',
        isNumeric: true,
      ),
      RequestQuestion(
        key: 'meals',
        label: 'How many meals should be prepared?',
        unitHint: 'e.g. 2 for lunch and dinner',
        isNumeric: true,
      ),
      _whenQuestion,
      RequestQuestion(
        key: 'notes',
        label: 'Any food preferences or allergies?',
        helpText: 'Vegetarian, no onion or garlic, allergies — anything the cook must know.',
      ),
    ],
    titleTemplate: 'Cooking request',
  ),
  'dish_washing': const RequestFormSpec(
    questions: [
      RequestQuestion(
        key: 'people',
        label: 'How many people live in the house?',
        unitHint: 'Number of people in the household',
        isNumeric: true,
      ),
      RequestQuestion(
        key: 'amount',
        label: 'Roughly how many dishes are there?',
        choices: ['A few (one meal)', "About a day's worth", 'A lot (two days or more)'],
      ),
      RequestQuestion(
        key: 'recurring',
        label: 'Is this a one-off or a regular job?',
        choices: ['Just this once', 'Regularly'],
      ),
      _whenQuestion,
    ],
    titleTemplate: 'Dish washing request',
  ),
  'clothes_washing': const RequestFormSpec(
    questions: [
      RequestQuestion(
        key: 'quantity',
        label: 'How much washing is there?',
        choices: ['Small (about one bucket)', 'Medium (about two buckets)', 'Large (more than that)'],
      ),
      RequestQuestion(
        key: 'method',
        label: 'How should it be washed?',
        choices: ['By hand', 'In a machine', 'Either is fine'],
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
    RequestQuestion(
      key: 'pickup',
      label: 'Where should it be picked up from?',
      unitHint: 'Address or area you are moving out of',
    ),
    RequestQuestion(
      key: 'destination',
      label: 'Where should it be taken to?',
      unitHint: 'Address or area you are moving in to',
    ),
    _whenQuestion,
    RequestQuestion(
      key: 'notes',
      label: 'What needs to be moved?',
      helpText: 'Furniture, appliances, boxes — and which floor, if there are stairs.',
    ),
  ],
  titleTemplate: 'House shifting request',
);

const _issueSpec = RequestFormSpec(
  questions: [
    RequestQuestion(
      key: 'notes',
      label: "What's the problem?",
      helpText: 'What is broken, what it does, and how long it has been like that.',
    ),
    _whenQuestion,
  ],
  titleTemplate: 'Repair request',
);

const _cleaningSpec = RequestFormSpec(
  questions: [
    RequestQuestion(
      key: 'type',
      label: 'What kind of cleaning do you need?',
      choices: ['Regular cleaning', 'Deep clean', 'Kitchen only', 'Bathroom only'],
    ),
    _whenQuestion,
    RequestQuestion(
      key: 'notes',
      label: 'Anything the cleaner should know?',
      helpText: 'Pets, rooms to skip, where the supplies are.',
    ),
  ],
  titleTemplate: 'House cleaning request',
);

const _genericSpec = RequestFormSpec(
  questions: [
    RequestQuestion(
      key: 'notes',
      label: 'What do you need help with?',
      helpText: 'Describe the work so a provider knows what they are taking on.',
    ),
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
