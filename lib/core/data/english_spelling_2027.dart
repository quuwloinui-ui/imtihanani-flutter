class EnglishSpellingRow {
  final List<String> cells;
  const EnglishSpellingRow(this.cells);
}

class EnglishSpellingTable {
  final String title;
  final List<String> headers;
  final List<EnglishSpellingRow> rows;

  const EnglishSpellingTable({
    required this.title,
    required this.headers,
    required this.rows,
  });
}

class EnglishSpellingTopic {
  final String id;
  final String numberLabel;
  final String title;
  final String summary;
  final List<String> rules;
  final List<EnglishSpellingTable> tables;
  final List<String> examples;

  const EnglishSpellingTopic({
    required this.id,
    required this.numberLabel,
    required this.title,
    required this.summary,
    this.rules = const [],
    this.tables = const [],
    this.examples = const [],
  });
}

const List<EnglishSpellingTopic> kEnglishSpelling2027 = [
  EnglishSpellingTopic(
    id: 'sp_intro',
    numberLabel: 'مقدمة',
    title: 'نظرة عامة على الإملاءات',
    summary:
        'تأتي في السؤال الثالث فرع C في ترتيب الأسئلة الوزارية بمجموع 6 نقاط وترك واحدة، وتقسم على اليونتات وتأتي نصاً من المنهج. نصيبها بالوزاري 10 درجات.',
    rules: [
      'تنويه: الإملاءات لا يجوز الخطأ فيها نهائياً وأي خطأ ولو كان بسيطاً ستخصم الدرجة من الطالب.',
      'مواضيع الإملاء: المجاميع، التحويل إلى صفات، البادئات، الاختصارات، الرسمي والغير رسمي، تحويل الأفعال إلى أسماء، المرادفات (تمارين صريحة كمرادفات أو بعض نقاط التوصيلات)، ومواضيع ثانوية (تصاريف الأفعال، إضافة ing, ed, er, s, es وغيرها).',
    ],
  ),
  EnglishSpellingTopic(
    id: 'sp_1',
    numberLabel: 'النوع الأول',
    title: 'المجاميع',
    summary:
        'بهذا النوع يختار بعض المجاميع مثلاً البرتقال أو التفاح أو الموز، جميع هذه الكلمات تابعة لصنف أو مجموعة الفواكه وهكذا... بالكتاب مثلاً مختار البلاستر أو الحبوب وغيرها وهذه الكلمات تابعة لصنف المعالجة.',
    tables: [
      EnglishSpellingTable(
        title: 'جدول المجاميع الوزارية',
        headers: [
          'Treatment معالجة',
          'Verbs أفعال',
          'joints مفاصل (الساق)',
          'joints مفاصل (الذراع)',
          'Inside & outside the body داخل وخارج الجسم',
        ],
        rows: [
          EnglishSpellingRow(['pills', 'breath', 'leg', 'arm', 'bones']),
          EnglishSpellingRow(['medicine', 'cough', 'knee', 'shoulder', 'blood']),
          EnglishSpellingRow(['cream', 'faint', 'ankle', 'elbow', 'heart']),
          EnglishSpellingRow(['plaster', 'sneeze', '------', 'wrist', 'stomach']),
          EnglishSpellingRow(['bandage', 'swallow', '------', '------', 'skin']),
        ],
      ),
    ],
    rules: [
      'تمرين C - ص 24:',
      '1. Name three joints in the arm : Wrist   Elbow   Shoulder',
      '2. Name two joints in the leg : Ankle   Knee',
      '3. Name two things for covering a cut : Plaster   Bandage',
    ],
    examples: [
      '1. joint in the arm : wrist',
      '2. joint in the arm, elbow',
      '3. joint in the leg : knee',
      '4. joint, ankle ; treatment, cream',
      '5. covering a cut ; plaster',
      '6. inside the body : heart',
      '7. elbow, joint ; medicine, treatment',
      '8. ( my ankle \\ elbow ) hurts I can\'t walk.',
      '9. My throat is very sore I can\'t ( swallow / swollen )',
    ],
  ),
  EnglishSpellingTopic(
    id: 'sp_2',
    numberLabel: 'النوع الثاني',
    title: 'البادئات',
    summary:
        'في اللغة الإنكليزية توجد بادئات ولاحقات وهي مجموعة أحرف نضيفها إما قبل أو بعد الكلمة. باليونت الأول البادئات هي: (in, il, ir, un, im)، وبالـيونت الثالث البادئة هي: (dis) لإعطاء معنى النفي.',
    rules: [
      'إذا بدأت الكلمة بالحرف L وأردت نفيها بإضافة بادئة لها نضع قبلها il.',
      'إذا بدأت الكلمة بالحرف r وأردت نفيها بإضافة بادئة لها نضع قبلها ir.',
      'إذا بدأت الكلمة بالحرف P, M وأردت نفيها بإضافة بادئة لها نضع قبلها im.',
      'إذا بدأت الكلمة بالحرف a, c, d, e وأردت نفيها بإضافة بادئة لها نضع قبلها in.',
      'أما بقية الحروف التي لم تذكر أعلاه إذا أردت نفيها بإضافة بادئة نضع قبلهن un.',
      'شواذ مهمة: Popular ; un popular | Pleasant ; un pleasant | Paved ; un paved | Countable ; un Countable | Conscious ; un Conscious | Lucky ; un Lucky | Formal ; in Formal | Smoker ; non Smoker.',
    ],
    examples: [
      'تمرين الحقيبة - ص 11: 1. incorrect | 2. immoral | 3. unfair | 4. inefficient | 5. unfortunate | 6. impatient | 7. unusual | 8. impolite | 9. unhealthy | 10. independent | 11. inconvenient | 12. unpleasant',
      'تمرين F - ص 23 (il, im, un, in): 1. Go and say hello. Don\'t be impolite. | 2. This exercise isn\'t impossible, but it\'s very hard. | 3. It\'s not unusual to see birds like that around here. | 4. I\'m afraid your answer is incorrect. Try again. | 5. It\'s illegal to sell cigarettes to teenagers.',
      'تمرين B - ص 24: 1. Our next English test is on (regular) irregular verbs. | 2. You\'ve finished tidying your room already? That\'s (possible) impossible ! | 3. It\'s (legal) illegal to use your phone while driving. | 4. I think people who don\'t take care of their health are (responsible) irresponsible . | 5. I need to get back to the gym. I\'m feeling very (fit) unfit . | 6. I can\'t believe Talal has hidden my phone again. He\'s so (mature) immature !',
    ],
  ),
  EnglishSpellingTopic(
    id: 'sp_3',
    numberLabel: 'النوع الثالث',
    title: 'التحويل إلى صفات',
    summary:
        'لتحويل اسم أو فعل إلى صفة نضيف مقطعاً مثل (ous, ive, ful, ly, ish). الجدول التالي يضم 14 كلمة مهمة في المنهج مع إضافاتها.',
    tables: [
      EnglishSpellingTable(
        title: 'تحويل الكلمات إلى صفات',
        headers: ['الكلمة', 'الإضافة', 'الصفة'],
        rows: [
          EnglishSpellingRow(['care', 'ful', 'careful']),
          EnglishSpellingRow(['colour', 'ful', 'colourful']),
          EnglishSpellingRow(['delight', 'ful', 'delightful']),
          EnglishSpellingRow(['dread', 'ful', 'dreadful']),
          EnglishSpellingRow(['wonder', 'ful', 'wonderful']),
          EnglishSpellingRow(['beauty', 'نقلب الـ y إلى i ونضع ful', 'beautiful']),
          EnglishSpellingRow(['mercy', 'نقلب الـ y إلى i ونضع ful', 'merciful']),
          EnglishSpellingRow(['pain', 'ful', 'painful']),
          EnglishSpellingRow(['peace', 'ful', 'peaceful']),
          EnglishSpellingRow(['harm', 'ful', 'harmful']),
          EnglishSpellingRow(['attract', 'ive', 'attractive']),
          EnglishSpellingRow(['luxury', 'نقلب الـ y إلى i ونضيف ous', 'luxurious']),
          EnglishSpellingRow(['spectacle', 'نحذف آخر حرفين ونضيف ular', 'spectacular']),
          EnglishSpellingRow(['excite', 'نحذف حرف e ونضيف ing', 'exciting']),
        ],
      ),
    ],
    examples: [
      '1. color, colorful : luxury, luxurious',
      '2. attract, attractive : delight, delightful',
      '3. Excite, Exciting : peace, peaceful',
      '4. attract, attractive : spectacle, spectacular',
      '5. beauty, beautiful : danger, dangerous',
      '6. mercy, merciful : pain, painful',
      '7. The adjective of delight is delightful',
    ],
  ),
  EnglishSpellingTopic(
    id: 'sp_4',
    numberLabel: 'النوع الرابع',
    title: 'الاختصارات',
    summary:
        'الاختصارات المطلوبة في المنهج (يجب الحفظ من الجهتين وعند الاختصار ضع نقطة بنهاية الكلمة).',
    tables: [
      EnglishSpellingTable(
        title: 'جدول الاختصارات',
        headers: ['الكلمة', 'الاختصار / الإضافة'],
        rows: [
          EnglishSpellingRow(['Company', 'Co.']),
          EnglishSpellingRow(['Computer', 'Comp.']),
          EnglishSpellingRow(['Office Buildings', 'Office bldgs.']),
          EnglishSpellingRow(['18 years', '18 yrs.']),
          EnglishSpellingRow(['available at Weekend', 'avail. at w_e.']),
          EnglishSpellingRow(['Speak English and Arabic', 'Spk. Engl. and arab.']),
          EnglishSpellingRow(['Driving License', 'Driving Lic.']),
          EnglishSpellingRow(['Experience', 'exp.']),
          EnglishSpellingRow(['Frequent', 'Freq.']),
          EnglishSpellingRow(['appointment', 'appt.']),
        ],
      ),
    ],
    examples: [
      '1. exp., experience, yrs., years.',
      '2. The abbreviation of computer, comp.',
      '3. Computer, Comp ; appointment, appt.',
      '4. frequent, freq., company, Co.',
      '5. 18 years, 18 yrs, driving license, driving lic.',
    ],
  ),
  EnglishSpellingTopic(
    id: 'sp_5',
    numberLabel: 'النوع الخامس',
    title: 'الرسمي والغير رسمي',
    summary:
        'ينقسم هذا الموضوع إلى اللغة الرسمية (Formal) وتُستخدم في المواقف الرسمية مثل العمل أو عند التحدث مع أشخاص غير معروفين، واللغة غير الرسمية (Informal / less formal) وتُستخدم في الحياة اليومية ومع الأصدقاء.',
    tables: [
      EnglishSpellingTable(
        title: 'الرسمي والأقل رسمية',
        headers: ['الرسمي - Formal', 'أقل رسمية - less formal', 'الترجمة'],
        rows: [
          EnglishSpellingRow(['Occurred', 'Happened', 'حدث']),
          EnglishSpellingRow(['Injured', 'hurt', 'مصاب']),
          EnglishSpellingRow(['alerted', 'called', 'اتصل']),
          EnglishSpellingRow(['investigate', 'find out', 'حقق']),
          EnglishSpellingRow(['property', 'stuff', 'ممتلكات']),
          EnglishSpellingRow(['robber', 'burglar', 'سارق']),
        ],
      ),
    ],
    examples: [
      '1. Injured, hurt ; alerted, called',
      '2. Alerted, called ; investigate, find out',
      '3. occurred, happened ; alerted, called',
      '4. property, stuff ; occurred, happened',
    ],
  ),
  EnglishSpellingTopic(
    id: 'sp_6',
    numberLabel: 'النوع السادس',
    title: 'اختصارات بدون حروف العلة',
    summary:
        'هذا الموضوع يعتمد على اختصارات تُحذف منها حروف العلة (a, e, i, o, u). المطلوب هو إعادة الحروف المحذوفة لتحويل الاختصار إلى الكلمة الكاملة الصحيحة.',
    tables: [
      EnglishSpellingTable(
        title: 'الكلمات بدون حروف العلة ومعها',
        headers: ['الكلمة بدون حروف العلة', 'الكلمة كاملة مع حروف العلة'],
        rows: [
          EnglishSpellingRow(['scrty grds', 'security guard']),
          EnglishSpellingRow(['plc offcrs', 'police officers']),
          EnglishSpellingRow(['cmptr tchncns', 'computer technicians']),
          EnglishSpellingRow(['scrty xprts', 'security experts']),
          EnglishSpellingRow(['cstms ffcrs', 'customs officers']),
          EnglishSpellingRow(['mtl dtctr', 'metal detector']),
          EnglishSpellingRow(['X-ry mchn', 'x-ray machine']),
          EnglishSpellingRow(['rdr spd gn', 'radar speed gun']),
          EnglishSpellingRow(['fngrprnts', 'fingerprints']),
          EnglishSpellingRow(['ftprnts', 'footprints']),
          EnglishSpellingRow(['wtnss ntrvws', 'witness interviews']),
        ],
      ),
    ],
  ),
  EnglishSpellingTopic(
    id: 'sp_7',
    numberLabel: 'النوع السابع',
    title: 'تحويل الأسماء إلى صفات',
    summary: 'تحويل الأسماء المطلوبة في المنهج إلى صفات.',
    tables: [
      EnglishSpellingTable(
        title: 'الاسم والصفة',
        headers: ['الاسم', 'الصفة'],
        rows: [
          EnglishSpellingRow(['qualification', 'qualified']),
          EnglishSpellingRow(['residence', 'residential']),
          EnglishSpellingRow(['comfort', 'comfortable']),
          EnglishSpellingRow(['experience', 'experienced']),
          EnglishSpellingRow(['tailor', 'tailored']),
          EnglishSpellingRow(['friend', 'friendly']),
        ],
      ),
    ],
  ),
  EnglishSpellingTopic(
    id: 'sp_8',
    numberLabel: 'النوع الثامن',
    title: 'الإضافات (s / ed / ing / er, more)',
    summary:
        'قواعد الإضافات الإملائية الأربع الأساسية: إضافة s الجمع، إضافة ed للماضي، إضافة ing للمضارع، وإضافة er / more للمقارنة مع شواذ كل قاعدة.',
    rules: [
      'أولاً: إضافة s الجمع:',
      '1 - تجمع الكلمات من خلال إضافة s في نهاية الكلمة: Book – Books | Pen – Pens | House – houses',
      '2 - أي كلمة تنتهي بالحروف أو المقاطع الآتية (x, o, ch, sh, s, ss, z) نضيف لها es: Box – boxes | Bus – buses | Hero – heroes | Dish – dishes | Branch – branches',
      '3 - أي كلمة تنتهي بالحرف y وقبله حرف علة نضيف s فقط: Boy – boys | Key – keys | Day – days',
      '4 - أي كلمة تنتهي بالحرف y وقبله حرف صحيح يقلب الـ y إلى i ونضيف es: Story – stories | Baby – babies',
      '5 - أي كلمة تنتهي بـ f, fe يقلب إلى v ونضيف es: Knife – knives | Wife – wives | Thief – thieves',
      'الشواذ (s الجمع): Person – people | goose – geese | Man – men | louse – lice | Woman – women | Mouse – mice | Child – children | Oasis – oases | Foot – feet | Tooth – teeth',
      'ثانياً: إضافة ed:',
      '1 - لتحويل الفعل إلى الماضي نضيف ed: Walk – walked | Help – helped | Look – looked',
      '2 - أي كلمة تنتهي بالحرف e نضيف فقط d: Save – saved | Like – liked | Live – lived | Sneeze – sneezed',
      '3 - أي كلمة تنتهي بالحرف y وقبله حرف علة نضيف ed فقط: Play – played | Stay – stayed | Enjoy – enjoyed',
      '4 - أي كلمة تنتهي بالحرف y وقبله حرف صحيح يقلب الـ y إلى i ونضيف ed: Study – studied | Cry – cried | Try – tried',
      '5 - أي كلمة تنتهي بحرف صحيح وقبله حرف علة واحد نضاعف الحرف الأخير (الصحيح) ونضيف ed: Hug – hugged | Stop – stopped | Plan – planned | Rob – robbed',
      'الشواذ (ed لا يحدث فيهم تكرار): Listen – listened | Inherit – inherited | Open – opened | fix – fixed | Happen – happened | Discover – discovered | Visit – visited | Offer – offered | Target – targeted',
      'ثالثاً: إضافة ing:',
      '1 - لتحويل الفعل إلى مضارع نضيف ing: Go – going | Walk – walking | Cook – cooking',
      '2 - أي كلمة تنتهي بالحرف e تحذف ونضيف ing: Have – having | Make – making | Drive – driving | Write – writing',
      '3 - أي كلمة تنتهي بالحرف w, x, y نضيف ing فقط: Play – playing | Stay – staying | Snow – snowing | Fix – fixing',
      '4 - أي كلمة تنتهي بالمقطع ie يقلب إلى y ونضيف ing: Lie – lying | Die – dying',
      '5 - أي كلمة تنتهي بحرف صحيح وقبله حرف علة واحد نضاعف الحرف الأخير (الصحيح) ونضيف ing: Plan – planning | Run – running | Swim – swimming | Stop – stopping | Sit – sitting',
      'الشواذ (ing لا يحدث فيهم تكرار): Listen – listening | Inherit – inheriting | Open – opening | Discover – discovering | Happen – happening | Visit – visiting | Target – targeting',
      'رابعاً: إضافة er, more:',
      '1 - أي كلمة مكونة من مقطع واحد نضيف er فقط: Short – shorter | Tall – taller | Old – older | Rich – richer',
      '2 - أي كلمة مكونة من مقطعين نضيف لها more فقط: Beautiful – more beautiful | Expensive – more expensive | Dangerous – more dangerous',
      '3 - أي كلمة تنتهي بالحرف e نضيف لها r فقط: Large – larger | Nice – nicer | Wise – wiser | Brave – braver',
      '4 - أي كلمة تنتهي بالحرف y يقلب إلى i ونضيف er: Easy – easier | Busy – busier | Happy – happier',
      '5 - أي كلمة تنتهي بحرف صحيح وقبله حرف علة واحد نضاعف الحرف الأخير (الصحيح) ونضيف er: Big – bigger | Hot – hotter | Sad – sadder',
      'الشواذ (er, more): Good, well – better | Far – farther | Little – less | Many, much – more | Bad – worse',
    ],
  ),
  EnglishSpellingTopic(
    id: 'sp_9',
    numberLabel: 'النوع التاسع',
    title: 'تصاريف الأفعال (في الإملاءات)',
    summary:
        'تنقسم الأفعال في اللغة الإنجليزية من حيث التصريف إلى التصريف الماضي (Past Form) والتصريف الثالث (Past Participle)، وتقسم إلى أفعال قياسية (يُضاف لها ed) وأفعال غير قياسية (Irregular Verbs) مقسمة إلى ستة أقسام.',
    tables: [
      EnglishSpellingTable(
        title: 'القسم الأول: الأفعال المتطابقة (لا يتغير شكلها)',
        headers: ['الفعل المجرد', 'الماضي', 'التصريف الثالث'],
        rows: [
          EnglishSpellingRow(['Cut', 'Cut', 'Cut']),
          EnglishSpellingRow(['Read', 'Read', 'Read']),
          EnglishSpellingRow(['Put', 'Put', 'Put']),
          EnglishSpellingRow(['Hit', 'Hit', 'Hit']),
          EnglishSpellingRow(['Let', 'Let', 'Let']),
          EnglishSpellingRow(['Hurt', 'Hurt', 'Hurt']),
          EnglishSpellingRow(['Cost', 'Cost', 'Cost']),
        ],
      ),
      EnglishSpellingTable(
        title: 'القسم الثاني: الأفعال ذات الشكل المتشابه (الماضي = التصريف الثالث)',
        headers: ['الفعل المجرد', 'الماضي', 'التصريف الثالث'],
        rows: [
          EnglishSpellingRow(['Lose', 'Lost', 'Lost']),
          EnglishSpellingRow(['Feel', 'Felt', 'Felt']),
          EnglishSpellingRow(['Get', 'Got', 'Got']),
          EnglishSpellingRow(['Win', 'Won', 'Won']),
          EnglishSpellingRow(['Say', 'Said', 'Said']),
          EnglishSpellingRow(['Keep', 'Kept', 'Kept']),
          EnglishSpellingRow(['Sleep', 'Slept', 'Slept']),
          EnglishSpellingRow(['Pay', 'Paid', 'Paid']),
          EnglishSpellingRow(['Lend', 'Lent', 'Lent']),
          EnglishSpellingRow(['Leave', 'Left', 'Left']),
          EnglishSpellingRow(['Meet', 'Met', 'Met']),
          EnglishSpellingRow(['Learn', 'Learnt', 'Learnt']),
          EnglishSpellingRow(['Have', 'Had', 'Had']),
          EnglishSpellingRow(['Find', 'Found', 'Found']),
          EnglishSpellingRow(['Build', 'Built', 'Built']),
          EnglishSpellingRow(['Make', 'Made', 'Made']),
          EnglishSpellingRow(['Tell', 'Told', 'Told']),
          EnglishSpellingRow(['Sit', 'Sat', 'Sat']),
          EnglishSpellingRow(['Catch', 'Caught', 'Caught']),
          EnglishSpellingRow(['Teach', 'Taught', 'Taught']),
          EnglishSpellingRow(['Hear', 'Heard', 'Heard']),
          EnglishSpellingRow(['Bring', 'Brought', 'Brought']),
          EnglishSpellingRow(['Buy', 'Bought', 'Bought']),
          EnglishSpellingRow(['Think', 'Thought', 'Thought']),
          EnglishSpellingRow(['Hold', 'Held', 'Held']),
          EnglishSpellingRow(['Spend', 'Spent', 'Spent']),
          EnglishSpellingRow(['Send', 'Sent', 'Sent']),
          EnglishSpellingRow(['Sell', 'Sold', 'Sold']),
        ],
      ),
      EnglishSpellingTable(
        title: 'القسم الثالث: أفعال تنتهي بـ (en) في التصريف الثالث',
        headers: ['الفعل المجرد', 'الماضي', 'التصريف الثالث'],
        rows: [
          EnglishSpellingRow(['Take', 'Took', 'Taken']),
          EnglishSpellingRow(['Break', 'Broke', 'Broken']),
          EnglishSpellingRow(['Speak', 'Spoke', 'Spoken']),
          EnglishSpellingRow(['Steal', 'Stole', 'Stolen']),
          EnglishSpellingRow(['Wake', 'Woke', 'Woken']),
          EnglishSpellingRow(['Write', 'Wrote', 'Written']),
          EnglishSpellingRow(['Wear', 'Wore', 'Worn']),
          EnglishSpellingRow(['Ride', 'Rode', 'Ridden']),
          EnglishSpellingRow(['Bite', 'Bit', 'Bitten']),
          EnglishSpellingRow(['Hide', 'Hid', 'Hidden']),
          EnglishSpellingRow(['Drive', 'Drove', 'Driven']),
          EnglishSpellingRow(['Fall', 'Fell', 'Fallen']),
          EnglishSpellingRow(['Eat', 'Ate', 'Eaten']),
          EnglishSpellingRow(['See', 'Saw', 'Seen']),
          EnglishSpellingRow(['Forget', 'Forgot', 'Forgotten']),
        ],
      ),
      EnglishSpellingTable(
        title: 'القسم الرابع: الأفعال متغيرة بحرف واحد',
        headers: ['الفعل المجرد', 'الماضي', 'التصريف الثالث'],
        rows: [
          EnglishSpellingRow(['Begin', 'Began', 'Begun']),
          EnglishSpellingRow(['Ring', 'Rang', 'Rung']),
          EnglishSpellingRow(['Sing', 'Sang', 'Sung']),
          EnglishSpellingRow(['Swim', 'Swam', 'Swum']),
          EnglishSpellingRow(['Come', 'Came', 'Come']),
          EnglishSpellingRow(['Become', 'Became', 'Become']),
          EnglishSpellingRow(['Run', 'Ran', 'Run']),
        ],
      ),
      EnglishSpellingTable(
        title: 'القسم الخامس: الأفعال الشائعة الأساسية',
        headers: ['الفعل المجرد', 'الماضي', 'التصريف الثالث'],
        rows: [
          EnglishSpellingRow(['Do', 'Did', 'Done']),
          EnglishSpellingRow(['Go', 'Went', 'Gone / Been']),
          EnglishSpellingRow(['Be', 'Was / Were', 'Been']),
        ],
      ),
      EnglishSpellingTable(
        title: 'القسم السادس: أفعال ذات نمط صوتي متشابه',
        headers: ['الفعل المجرد', 'الماضي', 'التصريف الثالث'],
        rows: [
          EnglishSpellingRow(['Know', 'Knew', 'Known']),
          EnglishSpellingRow(['Throw', 'Threw', 'Thrown']),
          EnglishSpellingRow(['Fly', 'Flew', 'Flown']),
          EnglishSpellingRow(['Grow', 'Grew', 'Grown']),
        ],
      ),
    ],
  ),
  EnglishSpellingTopic(
    id: 'sp_10',
    numberLabel: 'النوع العاشر',
    title: 'المرادفات',
    summary: 'جميع المرادفات الوزارية المطلوبة في سؤال الإملاء مع ترجمتها.',
    tables: [
      EnglishSpellingTable(
        title: 'جدول المرادفات الشامل',
        headers: ['الكلمة', 'المرادف'],
        rows: [
          EnglishSpellingRow(['Diet (النظام الغذائي)', 'what you eat (ما تأكله)']),
          EnglishSpellingRow(['Bring up (يربي)', 'to raise (children) (يربي الأطفال)']),
          EnglishSpellingRow(['occurred (حدث)', 'happened (حدث)']),
          EnglishSpellingRow(['alerted (ابلغ)', 'called (اتصل)']),
          EnglishSpellingRow(['injured (اصيب)', 'hurt (تأذى)']),
          EnglishSpellingRow(['investigate (يحقق)', 'find out (يتحقق)']),
          EnglishSpellingRow(['property (ممتلكات)', 'things (اغراض)']),
          EnglishSpellingRow(['robber (سارق)', 'burglar (لص)']),
          EnglishSpellingRow(['put someone in prison (يضع شخص ما في السجن)', 'arrest (يعتقل)']),
          EnglishSpellingRow(['there is nothing in it (لا يوجد شيء فيه)', 'empty (فارغ)']),
          EnglishSpellingRow(['A time limit (وقت محدد)', 'deadline (موعد نهائي)']),
          EnglishSpellingRow(['throw away / get rid of (يرمي بعيداً / يتخلص من)', 'dispose of (يتخلص من)']),
          EnglishSpellingRow(['branches (فروع)', 'parts (اقسام)']),
          EnglishSpellingRow(['join (ينضم)', 'become a member of (يصبح عضواً في)']),
          EnglishSpellingRow(['install (ينصب)', 'put in (ينزل)']),
          EnglishSpellingRow(['officer (ضابط)', 'someone in higher position (شخص ما في موقع عالي)']),
          EnglishSpellingRow(['supervise (يشرف على)', 'be in charge of (يكون مسؤولاً عن)']),
          EnglishSpellingRow(['civilian (مدني)', 'outside the military (خارج الجيش)']),
          EnglishSpellingRow(['very important (مهم جداً)', 'essential / vital (اساسي)']),
          EnglishSpellingRow(['not friendly (غير ودود)', 'enemy (عدو)']),
          EnglishSpellingRow(['to measure using math\'s (القياس باستخدام الرياضيات)', 'calculate (يحسب)']),
          EnglishSpellingRow(['make certain (يتأكد)', 'ensure (يتأكد)']),
          EnglishSpellingRow(['considers (يعتبر)', 'take into account (يأخذ في الاعتبار)']),
          EnglishSpellingRow(['not allowed by law (غير مسموح به قانونياً)', 'illegal (غير قانوني)']),
          EnglishSpellingRow(['to say something is true (قول شيء ما صحيح)', 'claim (ادعاء)']),
          EnglishSpellingRow(['yearly (سنوي)', 'annual (دوري)']),
          EnglishSpellingRow(['in a difficult situation (في موقف صعب)', 'under pressure (تحت الضغط)']),
          EnglishSpellingRow(['wanted and needed (مطلوب ومرغوب)', 'in demand (مطلوب)']),
          EnglishSpellingRow(['unemployed (عاطل عن العمل)', 'out of job (بلا عمل)']),
          EnglishSpellingRow(['extremely comfortable (مريح للغاية)', 'luxurious (فخم)']),
          EnglishSpellingRow(['fine welcome (ترحيب جيد)', 'hospitality (ضيافة)']),
          EnglishSpellingRow(['show / performance (عرض)', 'display (عرض)']),
          EnglishSpellingRow(['forever (للابد)', 'indefinitely (الى مالانهاية)']),
          EnglishSpellingRow(['about to happen (على وشك الحدوث)', 'around the corner (على وشك الحصول)']),
          EnglishSpellingRow(['taken quickly (يؤخذ بسرعة)', 'snatched (يختطف)']),
          EnglishSpellingRow(['health (صحة)', 'wellbeing (عافية)']),
          EnglishSpellingRow(['end , finish (ينهي)', 'run out (ينفذ)']),
          EnglishSpellingRow(['ugly (قبيح)', 'unattractive (غير جذاب)']),
          EnglishSpellingRow(['provide (يوفر)', 'supply (يزود)']),
          EnglishSpellingRow(['depend on (يعتمد على)', 'rely on (يعتمد على)']),
          EnglishSpellingRow(['the opposite of lower (عكس كلمة سفلي)', 'upper (علوي)']),
          EnglishSpellingRow(['deep valleys (وديان عميقة)', 'gorges (وديان)']),
          EnglishSpellingRow(['the opposite of deep (عكس كلمة عميق)', 'shallow (سطحي)']),
          EnglishSpellingRow(['the remain of buildings (بقايا البناء)', 'ruins (أنقاض)']),
          EnglishSpellingRow(['the sides of a river (جانبي النهر)', 'banks (ضفاف)']),
        ],
      ),
    ],
  ),
];
