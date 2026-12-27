import 'package:material_ui/material_ui.dart';

class DreamCollege {
  final String id;
  final String name;
  final String university;
  final double cutoff;
  final String category;
  final IconData icon;

  const DreamCollege({
    required this.id,
    required this.name,
    required this.university,
    required this.cutoff,
    required this.category,
    required this.icon,
  });
}

const List<DreamCollege> kIraqiDreamColleges = [
  // ===================== المجموعة الطبية =====================
  DreamCollege(
    id: 'med_baghdad',
    name: 'كلية الطب العام',
    university: 'جامعة بغداد',
    cutoff: 99.7,
    category: 'المجموعة الطبية',
    icon: Icons.medical_services_rounded,
  ),
  DreamCollege(
    id: 'med_kindi',
    name: 'كلية طب الكندي',
    university: 'جامعة بغداد',
    cutoff: 99.4,
    category: 'المجموعة الطبية',
    icon: Icons.medical_services_rounded,
  ),
  DreamCollege(
    id: 'med_mustansiriya',
    name: 'كلية الطب العام',
    university: 'الجامعة المستنصرية',
    cutoff: 99.3,
    category: 'المجموعة الطبية',
    icon: Icons.medical_services_rounded,
  ),
  DreamCollege(
    id: 'med_nahrain',
    name: 'كلية الطب العام',
    university: 'جامعة النهرين',
    cutoff: 99.4,
    category: 'المجموعة الطبية',
    icon: Icons.medical_services_rounded,
  ),
  DreamCollege(
    id: 'med_iraqiya',
    name: 'كلية الطب العام',
    university: 'الجامعة العراقية',
    cutoff: 99.1,
    category: 'المجموعة الطبية',
    icon: Icons.medical_services_rounded,
  ),
  DreamCollege(
    id: 'med_ibn_sina',
    name: 'كلية الطب العام',
    university: 'جامعة ابن سينا للعلوم الطبية',
    cutoff: 99.1,
    category: 'المجموعة الطبية',
    icon: Icons.medical_services_rounded,
  ),
  DreamCollege(
    id: 'med_mosul',
    name: 'كلية الطب العام',
    university: 'جامعة الموصل (نينوى)',
    cutoff: 99.0,
    category: 'المجموعة الطبية',
    icon: Icons.medical_services_rounded,
  ),
  DreamCollege(
    id: 'med_ninevah',
    name: 'كلية الطب العام',
    university: 'جامعة نينوى',
    cutoff: 98.9,
    category: 'المجموعة الطبية',
    icon: Icons.medical_services_rounded,
  ),
  DreamCollege(
    id: 'med_basra',
    name: 'كلية الطب العام',
    university: 'جامعة البصرة',
    cutoff: 99.1,
    category: 'المجموعة الطبية',
    icon: Icons.medical_services_rounded,
  ),
  DreamCollege(
    id: 'med_zahraa',
    name: 'كلية طب الزهراء',
    university: 'جامعة البصرة',
    cutoff: 98.9,
    category: 'المجموعة الطبية',
    icon: Icons.medical_services_rounded,
  ),
  DreamCollege(
    id: 'med_kufa',
    name: 'كلية الطب العام',
    university: 'جامعة الكوفة (النجف)',
    cutoff: 99.1,
    category: 'المجموعة الطبية',
    icon: Icons.medical_services_rounded,
  ),
  DreamCollege(
    id: 'med_jabir',
    name: 'كلية الطب العام',
    university: 'جامعة جابر بن حيان الطبية (النجف)',
    cutoff: 98.9,
    category: 'المجموعة الطبية',
    icon: Icons.medical_services_rounded,
  ),
  DreamCollege(
    id: 'med_babylon',
    name: 'كلية الطب العام',
    university: 'جامعة بابل',
    cutoff: 99.1,
    category: 'المجموعة الطبية',
    icon: Icons.medical_services_rounded,
  ),
  DreamCollege(
    id: 'med_hammurabi',
    name: 'كلية طب حمورابي',
    university: 'جامعة بابل',
    cutoff: 98.9,
    category: 'المجموعة الطبية',
    icon: Icons.medical_services_rounded,
  ),
  DreamCollege(
    id: 'med_karbala',
    name: 'كلية الطب العام',
    university: 'جامعة كربلاء',
    cutoff: 99.1,
    category: 'المجموعة الطبية',
    icon: Icons.medical_services_rounded,
  ),
  DreamCollege(
    id: 'med_anbar',
    name: 'كلية الطب العام',
    university: 'جامعة الأنبار',
    cutoff: 98.8,
    category: 'المجموعة الطبية',
    icon: Icons.medical_services_rounded,
  ),
  DreamCollege(
    id: 'med_fallujah',
    name: 'كلية الطب العام',
    university: 'جامعة الفلوجة (الأنبار)',
    cutoff: 98.7,
    category: 'المجموعة الطبية',
    icon: Icons.medical_services_rounded,
  ),
  DreamCollege(
    id: 'med_tikrit',
    name: 'كلية الطب العام',
    university: 'جامعة تكريت (صلاح الدين)',
    cutoff: 98.8,
    category: 'المجموعة الطبية',
    icon: Icons.medical_services_rounded,
  ),
  DreamCollege(
    id: 'med_kirkuk',
    name: 'كلية الطب العام',
    university: 'جامعة كركوك',
    cutoff: 98.9,
    category: 'المجموعة الطبية',
    icon: Icons.medical_services_rounded,
  ),
  DreamCollege(
    id: 'med_diyala',
    name: 'كلية الطب العام',
    university: 'جامعة ديالى',
    cutoff: 98.9,
    category: 'المجموعة الطبية',
    icon: Icons.medical_services_rounded,
  ),
  DreamCollege(
    id: 'med_dhiqar',
    name: 'كلية الطب العام',
    university: 'جامعة ذي قار',
    cutoff: 99.0,
    category: 'المجموعة الطبية',
    icon: Icons.medical_services_rounded,
  ),
  DreamCollege(
    id: 'med_qadisiyah',
    name: 'كلية الطب العام',
    university: 'جامعة القادسية (الديوانية)',
    cutoff: 98.9,
    category: 'المجموعة الطبية',
    icon: Icons.medical_services_rounded,
  ),
  DreamCollege(
    id: 'med_wasit',
    name: 'كلية الطب العام',
    university: 'جامعة واسط',
    cutoff: 98.9,
    category: 'المجموعة الطبية',
    icon: Icons.medical_services_rounded,
  ),
  DreamCollege(
    id: 'med_maysan',
    name: 'كلية الطب العام',
    university: 'جامعة ميسان',
    cutoff: 98.8,
    category: 'المجموعة الطبية',
    icon: Icons.medical_services_rounded,
  ),
  DreamCollege(
    id: 'med_muthanna',
    name: 'كلية الطب العام',
    university: 'جامعة المثنى',
    cutoff: 98.7,
    category: 'المجموعة الطبية',
    icon: Icons.medical_services_rounded,
  ),
  DreamCollege(
    id: 'dent_baghdad',
    name: 'كلية طب الأسنان',
    university: 'جامعة بغداد / المستنصرية / العراقية',
    cutoff: 98.5,
    category: 'المجموعة الطبية',
    icon: Icons.health_and_safety_rounded,
  ),
  DreamCollege(
    id: 'dent_provinces',
    name: 'كلية طب الأسنان',
    university: 'جامعات المحافظات (الموصل، البصرة، الكوفة، بابل...)',
    cutoff: 98.1,
    category: 'المجموعة الطبية',
    icon: Icons.health_and_safety_rounded,
  ),
  DreamCollege(
    id: 'pharm_baghdad',
    name: 'كلية الصيدلة',
    university: 'جامعة بغداد / المستنصرية / النهرين',
    cutoff: 98.3,
    category: 'المجموعة الطبية',
    icon: Icons.medication_rounded,
  ),
  DreamCollege(
    id: 'pharm_provinces',
    name: 'كلية الصيدلة',
    university: 'جامعات المحافظات (الموصل، البصرة، كربلاء، تكريت...)',
    cutoff: 97.8,
    category: 'المجموعة الطبية',
    icon: Icons.medication_rounded,
  ),
  DreamCollege(
    id: 'health_tech',
    name: 'كلية التقنيات الصحية والطبية',
    university: 'الجامعات التقنية (الوسطى، الشمالية، الجنوبية، الفرات الأوسط)',
    cutoff: 95.0,
    category: 'المجموعة الطبية',
    icon: Icons.biotech_rounded,
  ),
  DreamCollege(
    id: 'nursing_all',
    name: 'كلية التمريض',
    university: 'بغداد والمحافظات (الموصل، البصرة، كربلاء، ذي قار...)',
    cutoff: 92.5,
    category: 'المجموعة الطبية',
    icon: Icons.favorite_rounded,
  ),
  DreamCollege(
    id: 'vet_all',
    name: 'كلية الطب البيطري',
    university: 'بغداد، الموصل، البصرة، القادسية، كربلاء، ديالى',
    cutoff: 82.0,
    category: 'المجموعة الطبية',
    icon: Icons.pets_rounded,
  ),

  // ===================== الهندسة =====================
  DreamCollege(
    id: 'eng_petrol',
    name: 'هندسة النفط والغاز',
    university: 'جامعة بغداد / البصرة / كركوك / ميسان',
    cutoff: 96.5,
    category: 'الهندسة',
    icon: Icons.oil_barrel_rounded,
  ),
  DreamCollege(
    id: 'eng_arch',
    name: 'الهندسة المعمارية',
    university: 'جامعة بغداد / التكنولوجية / النهرين / الموصل',
    cutoff: 95.5,
    category: 'الهندسة',
    icon: Icons.architecture_rounded,
  ),
  DreamCollege(
    id: 'eng_biomed',
    name: 'هندسة الطب الحياتي',
    university: 'جامعة بغداد (الخوارزمي) / النهرين / التكنولوجية',
    cutoff: 95.0,
    category: 'الهندسة',
    icon: Icons.monitor_heart_rounded,
  ),
  DreamCollege(
    id: 'eng_ai_comp',
    name: 'هندسة الحاسوب والذكاء الاصطناعي',
    university: 'الجامعة التكنولوجية / بغداد / النهرين / الموصل',
    cutoff: 93.8,
    category: 'الهندسة',
    icon: Icons.memory_rounded,
  ),
  DreamCollege(
    id: 'eng_civil',
    name: 'الهندسة المدنية',
    university: 'بغداد والمحافظات (الموصل، البصرة، بابل، الكوفة، الأنبار)',
    cutoff: 91.5,
    category: 'الهندسة',
    icon: Icons.apartment_rounded,
  ),
  DreamCollege(
    id: 'eng_elec',
    name: 'الهندسة الكهربائية والإلكترونية',
    university: 'بغداد، التكنولوجية، الموصل، البصرة، تكريت، ديالى',
    cutoff: 90.0,
    category: 'الهندسة',
    icon: Icons.electrical_services_rounded,
  ),
  DreamCollege(
    id: 'eng_mech',
    name: 'الهندسة الميكانيكية والطائرات',
    university: 'بغداد، التكنولوجية، النهرين، الموصل، البصرة، كربلاء',
    cutoff: 88.5,
    category: 'الهندسة',
    icon: Icons.precision_manufacturing_rounded,
  ),
  DreamCollege(
    id: 'eng_chem',
    name: 'الهندسة الكيمياوية',
    university: 'بغداد، التكنولوجية، النهرين، البصرة، تكريت، القادسية',
    cutoff: 89.5,
    category: 'الهندسة',
    icon: Icons.science_rounded,
  ),
  DreamCollege(
    id: 'eng_tech',
    name: 'الكلية التقنية الهندسية',
    university: 'الجامعات التقنية (بغداد، الموصل، البصرة، كركوك، النجف)',
    cutoff: 86.0,
    category: 'الهندسة',
    icon: Icons.engineering_rounded,
  ),

  // ===================== التقنية والعلوم =====================
  DreamCollege(
    id: 'cs_cyber',
    name: 'علوم الحاسوب والأمن السيبراني',
    university: 'التكنولوجية، بغداد، النهرين، الموصل، البصرة، بابل',
    cutoff: 89.0,
    category: 'التقنية والعلوم',
    icon: Icons.security_rounded,
  ),
  DreamCollege(
    id: 'cs_it',
    name: 'تكنولوجيا المعلومات (IT)',
    university: 'جامعة نينوى / بابل / البصرة / تكريت / الأنبار',
    cutoff: 87.0,
    category: 'التقنية والعلوم',
    icon: Icons.computer_rounded,
  ),
  DreamCollege(
    id: 'sci_pure',
    name: 'كلية العلوم (كيمياء / فيزياء / بايولوجي / تحليلات)',
    university: 'جميع الجامعات الحكومية العراقية',
    cutoff: 84.5,
    category: 'التقنية والعلوم',
    icon: Icons.biotech_rounded,
  ),
  DreamCollege(
    id: 'sci_math',
    name: 'كلية علوم الرياضيات والإحصاء',
    university: 'بغداد، المستنصرية، الموصل، البصرة، الكوفة',
    cutoff: 76.0,
    category: 'التقنية والعلوم',
    icon: Icons.functions_rounded,
  ),
  DreamCollege(
    id: 'agri_all',
    name: 'كلية الزراعة والغابات',
    university: 'بغداد، الموصل، البصرة، الأنبار، تكريت، كركوك',
    cutoff: 66.0,
    category: 'التقنية والعلوم',
    icon: Icons.eco_rounded,
  ),

  // ===================== القانون والإدارية =====================
  DreamCollege(
    id: 'law_all',
    name: 'كلية القانون',
    university: 'بغداد، النهرين، الموصل، البصرة، بابل، الكوفة، كربلاء',
    cutoff: 85.0,
    category: 'القانون والإدارية',
    icon: Icons.gavel_rounded,
  ),
  DreamCollege(
    id: 'pol_sci',
    name: 'كلية العلوم السياسية',
    university: 'بغداد، النهرين، المستنصرية، الموصل، تكريت',
    cutoff: 76.5,
    category: 'القانون والإدارية',
    icon: Icons.account_balance_rounded,
  ),
  DreamCollege(
    id: 'admin_econ',
    name: 'كلية الإدارة والاقتصاد (محاسبة / مالية ومصرفية)',
    university: 'جميع الجامعات الحكومية العراقية',
    cutoff: 74.0,
    category: 'القانون والإدارية',
    icon: Icons.analytics_rounded,
  ),

  // ===================== التربية والإنسانية =====================
  DreamCollege(
    id: 'edu_pure',
    name: 'كلية التربية للعلوم الصرفة',
    university: 'ابن الهيثم (بغداد)، الموصل، البصرة، كربلاء، ديالى، ذي قار',
    cutoff: 81.5,
    category: 'التربية والإنسانية',
    icon: Icons.school_rounded,
  ),
  DreamCollege(
    id: 'edu_human',
    name: 'كلية التربية للعلوم الإنسانية',
    university: 'ابن رشد (بغداد)، الموصل، البصرة، بابل، الأنبار، واسط',
    cutoff: 75.0,
    category: 'التربية والإنسانية',
    icon: Icons.menu_book_rounded,
  ),
  DreamCollege(
    id: 'edu_basic',
    name: 'كلية التربية الأساسية',
    university: 'المستنصرية، الموصل، بابل، ميسان، ديالى، دهوك',
    cutoff: 72.0,
    category: 'التربية والإنسانية',
    icon: Icons.auto_stories_rounded,
  ),
  DreamCollege(
    id: 'lang_all',
    name: 'كلية اللغات (إنكليزي / ترجمة / لغات أخرى)',
    university: 'جامعة بغداد / الكوفة / البصرة / الموصل (الآداب)',
    cutoff: 82.0,
    category: 'التربية والإنسانية',
    icon: Icons.translate_rounded,
  ),
  DreamCollege(
    id: 'arts_all',
    name: 'كلية الآداب',
    university: 'بغداد، المستنصرية، العراقية، الموصل، البصرة، القادسية',
    cutoff: 70.0,
    category: 'التربية والإنسانية',
    icon: Icons.history_edu_rounded,
  ),
  DreamCollege(
    id: 'media_all',
    name: 'كلية الإعلام',
    university: 'جامعة بغداد / العراقية / ذي قار / أهل البيت',
    cutoff: 74.5,
    category: 'التربية والإنسانية',
    icon: Icons.campaign_rounded,
  ),
  DreamCollege(
    id: 'fine_arts',
    name: 'كلية الفنون الجميلة',
    university: 'بغداد، الموصل، البصرة، بابل، القادسية، ديالى',
    cutoff: 65.0,
    category: 'التربية والإنسانية',
    icon: Icons.palette_rounded,
  ),
  DreamCollege(
    id: 'pe_sport',
    name: 'كلية التربية البدنية وعلوم الرياضة',
    university: 'جميع الجامعات الحكومية العراقية',
    cutoff: 65.0,
    category: 'التربية والإنسانية',
    icon: Icons.sports_soccer_rounded,
  ),
];

enum SubjectScoreSource {
  exam,
  manual,
  baseline,
}

class SubjectRadarEntry {
  final String subject;
  final double score;
  final SubjectScoreSource source;
  final int examCount;

  const SubjectRadarEntry({
    required this.subject,
    required this.score,
    required this.source,
    this.examCount = 0,
  });
}

class LostMarksDiagnostic {
  final String subject;
  final double currentScore;
  final double targetScore;
  final double averageImpact;
  final String keyChapter;
  final String tip;

  const LostMarksDiagnostic({
    required this.subject,
    required this.currentScore,
    required this.targetScore,
    required this.averageImpact,
    required this.keyChapter,
    required this.tip,
  });
}

class WeeklyGapTask {
  final String id;
  final String subject;
  final String title;
  final String gainHint;
  final bool done;

  const WeeklyGapTask({
    required this.id,
    required this.subject,
    required this.title,
    required this.gainHint,
    this.done = false,
  });

  WeeklyGapTask copyWith({bool? done}) => WeeklyGapTask(
        id: id,
        subject: subject,
        title: title,
        gainHint: gainHint,
        done: done ?? this.done,
      );
}


class DreamProfession {
  final String id;
  final String titlePrefix;
  final String professionName;
  final String category;
  final String linkedCollegeId;
  final IconData icon;

  const DreamProfession({
    required this.id,
    required this.titlePrefix,
    required this.professionName,
    required this.category,
    required this.linkedCollegeId,
    required this.icon,
  });

  String formatName(String rawName) {
    final clean = rawName.trim();
    if (clean.isEmpty) return titlePrefix;
    if (clean.startsWith(titlePrefix)) return clean;
    return '$titlePrefix $clean';
  }
}

const List<DreamProfession> kIraqiDreamProfessions = [
  // القطاع الطبي والصحي
  DreamProfession(
    id: 'prof_doctor',
    titlePrefix: 'الطبيب',
    professionName: 'الطب العام والجراحة',
    category: 'المجموعة الطبية',
    linkedCollegeId: 'med_mosul',
    icon: Icons.medical_services_rounded,
  ),
  DreamProfession(
    id: 'prof_dentist',
    titlePrefix: 'طبيب الأسنان',
    professionName: 'طب وجراحة الفم والأسنان',
    category: 'المجموعة الطبية',
    linkedCollegeId: 'dent_baghdad',
    icon: Icons.health_and_safety_rounded,
  ),
  DreamProfession(
    id: 'prof_pharmacist',
    titlePrefix: 'الصيدلاني',
    professionName: 'الصيدلة والعلوم الدوائية',
    category: 'المجموعة الطبية',
    linkedCollegeId: 'pharm_baghdad',
    icon: Icons.medication_rounded,
  ),
  DreamProfession(
    id: 'prof_nurse',
    titlePrefix: 'الممرض',
    professionName: 'التمريض والرعاية الصحية',
    category: 'المجموعة الطبية',
    linkedCollegeId: 'nursing_all',
    icon: Icons.favorite_rounded,
  ),
  DreamProfession(
    id: 'prof_med_tech',
    titlePrefix: 'التقني الطبي',
    professionName: 'التقنيات الصحية والتحليلات المرضية',
    category: 'المجموعة الطبية',
    linkedCollegeId: 'health_tech',
    icon: Icons.biotech_rounded,
  ),
  DreamProfession(
    id: 'prof_vet',
    titlePrefix: 'الطبيب البيطري',
    professionName: 'الطب البيطري',
    category: 'المجموعة الطبية',
    linkedCollegeId: 'vet_all',
    icon: Icons.pets_rounded,
  ),

  // القطاع الهندسي والتقني
  DreamProfession(
    id: 'prof_eng_general',
    titlePrefix: 'المهندس',
    professionName: 'الهندسة (تخصص عام)',
    category: 'الهندسة',
    linkedCollegeId: 'eng_civil',
    icon: Icons.engineering_rounded,
  ),
  DreamProfession(
    id: 'prof_eng_arch',
    titlePrefix: 'المهندس المعماري',
    professionName: 'الهندسة المعمارية والتصميم',
    category: 'الهندسة',
    linkedCollegeId: 'eng_arch',
    icon: Icons.architecture_rounded,
  ),
  DreamProfession(
    id: 'prof_eng_petrol',
    titlePrefix: 'مهندس النفط',
    professionName: 'هندسة النفط والغاز',
    category: 'الهندسة',
    linkedCollegeId: 'eng_petrol',
    icon: Icons.oil_barrel_rounded,
  ),
  DreamProfession(
    id: 'prof_eng_ai',
    titlePrefix: 'مهندس الذكاء الاصطناعي',
    professionName: 'هندسة الحاسوب والذكاء الاصطناعي',
    category: 'الهندسة',
    linkedCollegeId: 'eng_ai_comp',
    icon: Icons.memory_rounded,
  ),
  DreamProfession(
    id: 'prof_eng_biomed',
    titlePrefix: 'مهندس الطب الحياتي',
    professionName: 'هندسة الطب الحياتي والأجهزة الطبية',
    category: 'الهندسة',
    linkedCollegeId: 'eng_biomed',
    icon: Icons.monitor_heart_rounded,
  ),
  DreamProfession(
    id: 'prof_eng_civil',
    titlePrefix: 'المهندس المدني',
    professionName: 'الهندسة المدنية والإنشاءات',
    category: 'الهندسة',
    linkedCollegeId: 'eng_civil',
    icon: Icons.apartment_rounded,
  ),
  DreamProfession(
    id: 'prof_eng_elec',
    titlePrefix: 'المهندس الكهربائي',
    professionName: 'الهندسة الكهربائية والإلكترونية',
    category: 'الهندسة',
    linkedCollegeId: 'eng_elec',
    icon: Icons.electrical_services_rounded,
  ),
  DreamProfession(
    id: 'prof_eng_mech',
    titlePrefix: 'المهندس الميكانيكي',
    professionName: 'الهندسة الميكانيكية والطائرات',
    category: 'الهندسة',
    linkedCollegeId: 'eng_mech',
    icon: Icons.precision_manufacturing_rounded,
  ),
  DreamProfession(
    id: 'prof_eng_chem',
    titlePrefix: 'المهندس الكيمياوي',
    professionName: 'الهندسة الكيمياوية',
    category: 'الهندسة',
    linkedCollegeId: 'eng_chem',
    icon: Icons.science_rounded,
  ),
  DreamProfession(
    id: 'prof_eng_tech',
    titlePrefix: 'المهندس التقني',
    professionName: 'الكلية التقنية الهندسية',
    category: 'الهندسة',
    linkedCollegeId: 'eng_tech',
    icon: Icons.engineering_rounded,
  ),

  // التقنية والعلوم
  DreamProfession(
    id: 'prof_programmer',
    titlePrefix: 'المبرمج',
    professionName: 'علوم الحاسوب وتكنولوجيا المعلومات',
    category: 'التقنية والعلوم',
    linkedCollegeId: 'cs_it',
    icon: Icons.computer_rounded,
  ),
  DreamProfession(
    id: 'prof_cyber',
    titlePrefix: 'خبير الأمن السيبراني',
    professionName: 'الأمن السيبراني والشبكات',
    category: 'التقنية والعلوم',
    linkedCollegeId: 'cs_cyber',
    icon: Icons.security_rounded,
  ),
  DreamProfession(
    id: 'prof_scientist',
    titlePrefix: 'العالِم',
    professionName: 'كلية العلوم (كيمياء / فيزياء / أحياء)',
    category: 'التقنية والعلوم',
    linkedCollegeId: 'sci_pure',
    icon: Icons.biotech_rounded,
  ),
  DreamProfession(
    id: 'prof_math',
    titlePrefix: 'الخبير الإحصائي',
    professionName: 'علوم الرياضيات والإحصاء',
    category: 'التقنية والعلوم',
    linkedCollegeId: 'sci_math',
    icon: Icons.functions_rounded,
  ),
  DreamProfession(
    id: 'prof_agri',
    titlePrefix: 'المهندس الزراعي',
    professionName: 'الزراعة والغابات',
    category: 'التقنية والعلوم',
    linkedCollegeId: 'agri_all',
    icon: Icons.eco_rounded,
  ),

  // القانون والإدارة
  DreamProfession(
    id: 'prof_lawyer',
    titlePrefix: 'المحامي',
    professionName: 'القانون والقضاء',
    category: 'القانون والإدارية',
    linkedCollegeId: 'law_all',
    icon: Icons.gavel_rounded,
  ),
  DreamProfession(
    id: 'prof_diplomat',
    titlePrefix: 'الدبلوماسي',
    professionName: 'العلوم السياسية والعلاقات الدولية',
    category: 'القانون والإدارية',
    linkedCollegeId: 'pol_sci',
    icon: Icons.account_balance_rounded,
  ),
  DreamProfession(
    id: 'prof_accountant',
    titlePrefix: 'المحاسب',
    professionName: 'الإدارة والاقتصاد والمصارف',
    category: 'القانون والإدارية',
    linkedCollegeId: 'admin_econ',
    icon: Icons.analytics_rounded,
  ),

  // التربية والإنسانية والوظائف الأخرى
  DreamProfession(
    id: 'prof_professor',
    titlePrefix: 'الأستاذ',
    professionName: 'التربية للعلوم الصرفة والإنسانية',
    category: 'التربية والإنسانية',
    linkedCollegeId: 'edu_pure',
    icon: Icons.school_rounded,
  ),
  DreamProfession(
    id: 'prof_teacher',
    titlePrefix: 'المعلّم',
    professionName: 'التربية الأساسية والتعليم',
    category: 'التربية والإنسانية',
    linkedCollegeId: 'edu_basic',
    icon: Icons.auto_stories_rounded,
  ),
  DreamProfession(
    id: 'prof_translator',
    titlePrefix: 'المترجم',
    professionName: 'اللغات والترجمة',
    category: 'التربية والإنسانية',
    linkedCollegeId: 'lang_all',
    icon: Icons.translate_rounded,
  ),
  DreamProfession(
    id: 'prof_researcher',
    titlePrefix: 'الباحث',
    professionName: 'الآداب والعلوم الإنسانية',
    category: 'التربية والإنسانية',
    linkedCollegeId: 'arts_all',
    icon: Icons.history_edu_rounded,
  ),
  DreamProfession(
    id: 'prof_journalist',
    titlePrefix: 'الإعلامي',
    professionName: 'الإعلام والصحافة',
    category: 'التربية والإنسانية',
    linkedCollegeId: 'media_all',
    icon: Icons.campaign_rounded,
  ),
  DreamProfession(
    id: 'prof_artist',
    titlePrefix: 'الفنان',
    professionName: 'الفنون الجميلة والتصميم',
    category: 'التربية والإنسانية',
    linkedCollegeId: 'fine_arts',
    icon: Icons.palette_rounded,
  ),
  DreamProfession(
    id: 'prof_coach',
    titlePrefix: 'المدرب الرياضي',
    professionName: 'التربية البدنية وعلوم الرياضة',
    category: 'التربية والإنسانية',
    linkedCollegeId: 'pe_sport',
    icon: Icons.sports_soccer_rounded,
  ),
  DreamProfession(
    id: 'prof_pilot',
    titlePrefix: 'الكابتن الطيار',
    professionName: 'الطيران المدني والكلية الجوية',
    category: 'وظائف وتخصصات أخرى',
    linkedCollegeId: 'eng_mech',
    icon: Icons.flight_takeoff_rounded,
  ),
  DreamProfession(
    id: 'prof_officer',
    titlePrefix: 'الضابط',
    professionName: 'الكلية العسكرية وكلية الشرطة',
    category: 'وظائف وتخصصات أخرى',
    linkedCollegeId: 'law_all',
    icon: Icons.shield_rounded,
  ),
];
