import '../models/user_profile.dart';

/// A question and its answer under Profile → FAQs.
typedef Faq = ({String question, String answer});

/// A how-to under Profile → Help: a title and its steps.
typedef HelpTopic = ({String title, List<String> steps});

/// Text for the Help and FAQs pages. Sample content: replace the contact
/// details and answers with the school's own.
abstract final class HelpContent {
  /// Who to contact for problems the app cannot solve.
  static const contactName = 'School Office (sample)';
  static const contactEmail = 'office@school.edu.my';
  static const contactHours = 'Monday to Friday, 7:30 AM – 4:30 PM';

  /// How-tos for [role], in order.
  static List<HelpTopic> topicsFor(UserRole role) => switch (role) {
    UserRole.teacher => _teacherTopics,
    UserRole.admin => _adminTopics,
  };

  /// Questions for [role], in order.
  static List<Faq> faqsFor(UserRole role) => [
    ...switch (role) {
      UserRole.teacher => _teacherFaqs,
      UserRole.admin => _adminFaqs,
    },
    ..._sharedFaqs,
  ];

  static const _lookTopic = (
    title: 'Change how the app looks',
    steps: [
      'Open Profile → Accessibility.',
      'Pick Light, Dark or Read mode.',
      'Drag the slider to make text bigger or smaller.',
    ],
  );

  static const _teacherTopics = <HelpTopic>[
    (
      title: 'Take today’s attendance',
      steps: [
        'Open the Attendance tab and choose your class.',
        'Mark each student present, absent or late.',
        'Submit it. You can still change it until the office processes it.',
      ],
    ),
    (
      title: 'Look after your students',
      steps: [
        'Open the Students tab and choose your class.',
        'Add a student, or open one to edit their guardian’s details.',
        'Students who leave are archived, never deleted.',
      ],
    ),
    _lookTopic,
  ];

  static const _adminTopics = <HelpTopic>[
    (
      title: 'Process submitted registers',
      steps: [
        'Open the Submissions tab → View attendance submission.',
        'Key each register into the school system.',
        'Press Done. Press Undo if it was marked by mistake.',
      ],
    ),
    (
      title: 'Assign a class teacher',
      steps: [
        'Open the Submissions tab → Assign teacher to class.',
        'Choose the class, then the teacher.',
        'The class appears on the teacher’s screens straight away.',
      ],
    ),
    _lookTopic,
  ];

  static const _teacherFaqs = <Faq>[
    (
      question: 'Why can’t I see my class?',
      answer:
          'Classes are assigned by the school administrator. If your class '
          'is missing, ask them to assign you as its class teacher.',
    ),
    (
      question: 'Can I change attendance after submitting?',
      answer:
          'Yes, until the office marks the register as processed. After '
          'that, ask the administrator to undo it.',
    ),
    (
      question: 'Can I change my homeroom class?',
      answer:
          'No. Only the administrator can change class assignments, so the '
          'records stay correct.',
    ),
  ];

  static const _adminFaqs = <Faq>[
    (
      question: 'How do I add a new administrator?',
      answer:
          'Administrators are set up in the Firebase console: create the '
          'account, then set role to "admin" in users/{uid}.',
    ),
    (
      question: 'A teacher changed a register after I processed it?',
      answer:
          'They cannot. A processed register is locked; press Undo first if '
          'the teacher needs to correct it.',
    ),
  ];

  static const _sharedFaqs = <Faq>[
    (
      question: 'Who can see my settings?',
      answer:
          'Only you. Your look, text size and language are saved to your '
          'account, so they follow you to any phone you sign in on.',
    ),
    (
      question: 'I forgot my password. What do I do?',
      answer:
          'Sign out, then press Forgot password on the login screen. A reset '
          'link is sent to your email.',
    ),
  ];
}
