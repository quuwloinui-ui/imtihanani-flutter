class EnglishUnseenExample {
  final String passage;
  final List<String> questions;

  const EnglishUnseenExample({
    required this.passage,
    required this.questions,
  });
}

class EnglishUnseenSection {
  final String id;
  final String title;
  final String subtitle;
  final String summary;
  final List<String> bullets;
  final List<String> tableHeaders;
  final List<List<String>> tableRows;
  final List<EnglishUnseenExample> examples;

  const EnglishUnseenSection({
    required this.id,
    required this.title,
    this.subtitle = '',
    this.summary = '',
    this.bullets = const [],
    this.tableHeaders = const [],
    this.tableRows = const [],
    this.examples = const [],
  });
}

const List<EnglishUnseenSection> kEnglishUnseen2027 = [
  EnglishUnseenSection(
    id: 'overview',
    title: 'القطعة الخارجية',
    subtitle: 'مقدمة وتوزيع الدرجات وأنواع الأسئلة',
    summary: 'القطعة الخارجية ليست بمعضلة ولا هي سؤال ملغوم وتحتاج فقط تعلم أساسيات الحل والتفكير الصحيح حيث تحتاج 40% اساسيات حل وترتيب الجمل والتفكير الصح وهذا سوف نتعلمه بهذا الملخص البسيط، وتحتاج 60% ترجمة وسوف نطور هذا الجانب بالتدريب على حل نسخ وزارية سابقة.',
    bullets: [
      'تأتي في السؤال الأول فرع A',
      'حصتها بالوزاري 10 درجات ومكونة من 6 نقاط مع ترك واحدة.',
      'القطعة الخارجية تحتوي على 4 أنواع أساسية من الأسئلة :',
      'اولاً : اسئلة الـ WH-Questions.',
      'ثانياً : لأسئلة التي تبدأ بفعل مساعد.',
      'ثالثاً : اسئلة الـ T/F .',
      'رابعاً : اسئلة اختيار العنوان المناسب (suitable title).',
    ],
  ),
  EnglishUnseenSection(
    id: 'type_1_wh_questions',
    title: 'النوع الأول',
    subtitle: '1 النوع الأول — WH-Questions',
    summary: 'وهي الأسئلة التي تبدأ بأدوات السؤال الاتية : بعدما عرفنا معاني واستخدام أدوات السؤال الان نتعرف شكل السؤال :',
    bullets: [
      'شكل السؤال : أداة السؤال + الفعل المساعد + الفاعل + الفعل + comp...?',
      'ملاحظة : بعض الأسئلة لا تحتوي على فعل رئيسي او تكملة',
    ],
    tableHeaders: ['أداة السؤال', 'معناها', 'الاستخدام'],
    tableRows: [
      ['What', 'ماذا', 'السؤال عن غير العاقل'],
      ['Why', 'لماذا', 'سؤال عن السبب'],
      ['When', 'متى', 'سؤال عن الوقت'],
      ['Where', 'أين', 'سؤال عن المكان'],
      ['Who', 'من', 'سؤال عن الفاعل العاقل'],
      ['Whose', 'لمن', 'سؤال عن الملكية'],
      ['How', 'كيف', 'سؤال عن الكيفية'],
      ['Which', 'أي', 'سؤال عن الاختيار'],
      ['What time', 'كم الوقت', 'سؤال عن الوقت'],
      ['What kind', 'ما نوع', 'سؤال عن الوصف'],
      ['How old', 'كم العمر', 'سؤال عن العمر'],
      ['How much', 'كم الكمية', 'سؤال عن الكمية'],
      ['How many', 'كم العدد', 'سؤال عن المعدود'],
      ['How long', 'كم المدة', 'سؤال عن مدة زمنية'],
      ['How often', 'كم مرة', 'سؤال عن التكرار'],
      ['How far', 'كم البعد', 'سؤال عن البعد المسافة'],
    ],
  ),
  EnglishUnseenSection(
    id: 'type_1_practice_a',
    title: 'تطبيق عملي نوع A',
    subtitle: 'النوع الأول — تطبيق عملي نوع A',
    summary: 'اذا كان الفعل المساعد من مجموعة To be, To have او الأفعال الناقصة الباقية:',
    examples: [
      EnglishUnseenExample(
        passage: 'Nour is a doctor. She works at a busy hospital in the city. She helps sick people every day. She can speak three languages and understands her patients well. She has a small office where she meets her patients. Nour must wear a white coat and follow health rules. She is always kind and calm. Next month, she will travel to Germany for a medical course.',
        questions: ['1. Who is Nour?', '2. Where is her hospital?', '3. What can she speak?', '4. What has she in the hospital?', '5. When will she travel to Germany?', '6. Where will she go next month?'],
      ),
    ],
  ),
  EnglishUnseenSection(
    id: 'type_1_practice_b',
    title: 'تطبيق عملي نوع B',
    subtitle: 'النوع الأول — تطبيق عملي نوع B',
    summary: 'اذا كان الفعل المساعد من مجموعة do , does , did :',
    examples: [
      EnglishUnseenExample(
        passage: 'Nora went to the library last evening because she wanted to return some books',
        questions: ['Ex : Where did Nora go?'],
      ),
      EnglishUnseenExample(
        passage: 'Ali loves playing football with his friends after school. They meet at the park and play for two hours. Yesterday, Ali scored three goals in an exciting match. He felt very happy because his team won.',
        questions: ['1. What does Ali love doing after school?', '2. Where do they play football?', '3. How long do they play at the park?', '4. How many goals did Ali score yesterday?', '5. Why did he feel happy?'],
      ),
      EnglishUnseenExample(
        passage: 'Lena helps her mother cook dinner every evening. She learns new recipes and enjoys spending time in the kitchen. Last night, they made a delicious chicken soup. Her father said it was the best meal of the week.',
        questions: ['1. Who does Lena help every evening?', '2. What does she enjoy doing in the kitchen?', '3. What did they cook last night?', '4. When do they usually cook together?', '5. What did her father say about the meal?'],
      ),
    ],
  ),
  EnglishUnseenSection(
    id: 'type_2_auxiliary',
    title: 'النوع الثاني',
    subtitle: '2 النوع الثاني — الذي يبدأ بفعل مساعد',
    summary: 'الأفعال المساعدة هي : وهذا النوع يكون الحل بـ yes او No فقط وحسب القاعدة الاتية :',
    bullets: [
      'Yes , + نقلب اول كلمتين',
      'No , + نقلب اول كلمتين + Not',
    ],
    tableHeaders: [],
    tableRows: [
      ['can-could', 'shall-should', 'may-might', 'was-were'],
      ['have -has- had', 'am-is-are', 'will-would', 'do-does-did'],
    ],
  ),
  EnglishUnseenSection(
    id: 'type_2_pronouns',
    title: 'النوع الثاني — الضمائر',
    subtitle: 'ملاحظة : عند الحل نكتب الضمير عوضا عن فاعل الجملة :',
    summary: 'عند الحل نكتب الضمير عوضا عن فاعل الجملة :',
    tableHeaders: ['فاعل الجملة', 'الضمير'],
    tableRows: [
      ['اسم مذكر', 'He'],
      ['اسم مؤنث', 'She'],
      ['جمع', 'They'],
      ['غير عاقل', 'It'],
    ],
  ),
  EnglishUnseenSection(
    id: 'type_2_practice',
    title: 'النوع الثاني — تطبيق عملي',
    subtitle: 'تطبيق عملي',
    summary: 'ملاحظة : الأسئلة التي تبدأ بفعل مساعد ويحتوي السؤال على or ففي هذه الحالة يكون اختيار الجواب من السؤال قبل او بعد or حسب القطعة.',
    bullets: [
      'ملاحظة : الأسئلة التي تبدأ بفعل مساعد ويحتوي السؤال على or ففي هذه الحالة يكون اختيار الجواب من السؤال قبل او بعد or حسب القطعة.',
    ],
    examples: [
      EnglishUnseenExample(
        passage: 'Ahmed bought a new phone last week he went to the store with his friend the phone is black and has a good camera he will use it to take photos and call his family.',
        questions: ['1.will Ahmed use the phone to take photos?', '2.could Ahmed buy the phone without going to the store?', '3.Did Ahmed go alone to the store?', '4.Did Ahmed buy a new phone?'],
      ),
      EnglishUnseenExample(
        passage: '',
        questions: ['Ex : did the boy read the book at home or at school ?'],
      ),
    ],
  ),
  EnglishUnseenSection(
    id: 'type_3_tf_and_choices',
    title: 'النوع الثالث',
    subtitle: '3 النوع الثالث — اسئلة الاختيارات و الـ T/F',
    summary: 'الـ T/F : وتأتي في الأسئلة جملة واحدة فقط وفي هذه الحالة :',
    bullets: [
      'عند وجود الجملة المعطاة في السؤال نفسها في القطعة نختار T',
      'وعند عدم وجود الجملة المعطاة في السؤال نفسها في القطعة نختار F',
      'الاختيارات : تعتمد على المعلومات في القطعة ولا تخضع الى ملاحظات قواعدية.',
    ],
  ),
  EnglishUnseenSection(
    id: 'type_4_suitable_title',
    title: 'النوع الرابع',
    subtitle: '4 النوع الرابع — اعط عنوان مناسب للقطعة (Give the passage a suitable title)',
    summary: 'مفتاحي لهذا السؤال هو كلمة title وغالبا يأتي في النقطة السادسة من اسئلة القطعة.',
    bullets: [
      'انتبه :',
      'غالبا نجد العنوان بأول سطر او نختار الكلمة المتكررة في القطعة وبعض الأحيان يكون الفاعل الذي في الأسئلة هو العنوان.',
      'هذا السؤال مساعدة اختار أي عنوان ما عدا العبارات التالية : (nice story - beautiful story - short story) .',
    ],
  ),
];
