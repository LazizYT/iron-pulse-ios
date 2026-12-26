import Foundation

enum IronL10n {
    private static let kgToLb = 2.2046226218

    static func t(_ key: String, _ lang: AppLanguage) -> String {
        if let entry = dict[key], let value = entry[lang] {
            return value
        }
        return dict[key]?[.ru] ?? key
    }

    static func weekdaysShort(_ lang: AppLanguage) -> [String] {
        switch lang {
        case .ru: ["ПН", "ВТ", "СР", "ЧТ", "ПТ", "СБ", "ВС"]
        case .en: ["MO", "TU", "WE", "TH", "FR", "SA", "SU"]
        case .uz: ["DU", "SE", "CH", "PA", "JU", "SH", "YA"]
        case .tr: ["PT", "SA", "ÇA", "PE", "CU", "CT", "PZ"]
        case .kg: ["ДШ", "ШШ", "ШР", "БШ", "ЖМ", "ИШ", "ЖШ"]
        }
    }

    static func weekdayFull(_ index: Int, _ lang: AppLanguage) -> String {
        let lists: [AppLanguage: [String]] = [
            .ru: ["Понедельник", "Вторник", "Среда", "Четверг", "Пятница", "Суббота", "Воскресенье"],
            .en: ["Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday", "Sunday"],
            .uz: ["Dushanba", "Seshanba", "Chorshanba", "Payshanba", "Juma", "Shanba", "Yakshanba"],
            .tr: ["Pazartesi", "Salı", "Çarşamba", "Perşembe", "Cuma", "Cumartesi", "Pazar"],
            .kg: ["Дүйшөмбү", "Шейшемби", "Шаршемби", "Бейшемби", "Жума", "Ишемби", "Жекшемби"],
        ]
        let arr = lists[lang] ?? lists[.ru]!
        let safe = ((index % 7) + 7) % 7
        return arr[safe]
    }

    static func goalLabel(_ goal: FitnessGoal, _ lang: AppLanguage) -> String {
        switch goal {
        case .bulk: t("goal_bulk", lang)
        case .cut: t("goal_cut", lang)
        case .maintain: t("goal_maintain", lang)
        }
    }

    static func mealTypeLabel(_ type: MealType, _ lang: AppLanguage) -> String {
        switch type {
        case .breakfast: t("meal_breakfast", lang)
        case .lunch: t("meal_lunch", lang)
        case .snack: t("meal_snack", lang)
        case .dinner: t("meal_dinner", lang)
        }
    }

    static func themeLabel(_ theme: AppTheme, _ lang: AppLanguage) -> String {
        switch theme {
        case .dark: t("theme_dark", lang)
        case .light: t("theme_light", lang)
        case .system: t("theme_system", lang)
        }
    }

    static func musicFilterLabel(_ filter: MusicFilter, _ lang: AppLanguage) -> String {
        switch filter {
        case .all: t("filter_all", lang)
        case .favorites: t("filter_favorites", lang)
        case .recent: t("filter_recent", lang)
        case .alpha: t("filter_alpha", lang)
        }
    }

    // MARK: - Unit conversions

    static func displayWeightValue(_ kg: Double, unit: WeightUnit) -> Double {
        let raw = unit == .lb ? kg * kgToLb : kg
        return (raw * 10.0).rounded() / 10.0
    }

    static func kgFromDisplay(_ value: Double, unit: WeightUnit) -> Double {
        unit == .lb ? value / kgToLb : value
    }

    static func weightStepKg(for unit: WeightUnit) -> Double {
        unit == .lb ? (5.0 / kgToLb) : 2.5
    }

    static func formatWeight(_ kg: Double, unit: WeightUnit, lang: AppLanguage, includeUnit: Bool = true) -> String {
        let val = displayWeightValue(kg, unit: unit)
        let numStr = val.truncatingRemainder(dividingBy: 1.0) == 0 ? String(Int(val)) : String(format: "%.1f", val)
        return includeUnit ? "\(numStr) \(unit.symbol(lang: lang))" : numStr
    }

    static func formatHeight(_ cm: Double, unit: HeightUnit, lang: AppLanguage) -> String {
        if unit == .ft {
            let totalInches = Int((cm / 2.54).rounded())
            let feet = totalInches / 12
            let inches = totalInches % 12
            return "\(feet)'\(inches)\""
        }
        let unitStr = lang == .en ? "cm" : "см"
        return "\(Int(cm.rounded())) \(unitStr)"
    }

    private static let dict: [String: [AppLanguage: String]] = [
        "tab_overview": [.ru: "Обзор", .en: "Home", .uz: "Asosiy", .tr: "Özet", .kg: "Башкы"],
        "tab_plan": [.ru: "План", .en: "Plan", .uz: "Reja", .tr: "Plan", .kg: "План"],
        "tab_records": [.ru: "Рекорды", .en: "PRs", .uz: "Rekordlar", .tr: "Rekorlar", .kg: "Рекорддор"],
        "tab_nutrition": [.ru: "Питание", .en: "Food", .uz: "Ovqat", .tr: "Beslenme", .kg: "Тамактануу"],
        "tab_music": [.ru: "Музыка", .en: "Music", .uz: "Musiqa", .tr: "Müzik", .kg: "Музыка"],

        "overview_title": [.ru: "Стань сильнее.", .en: "Get stronger.", .uz: "Kuchliroq bo'l.", .tr: "Daha güçlü ol.", .kg: "Күчтүүрөөк бол."],
        "hello": [.ru: "Привет", .en: "Hi", .uz: "Salom", .tr: "Merhaba", .kg: "Салам"],
        "day_badge": [.ru: "ДЕНЬ", .en: "DAY", .uz: "KUN", .tr: "GÜN", .kg: "КҮН"],
        "activity_header": [.ru: "ТВОЯ АКТИВНОСТЬ", .en: "YOUR ACTIVITY", .uz: "FAOLLIGINGIZ", .tr: "AKTİVİTENİZ", .kg: "АКТИВДҮҮЛҮК"],
        "this_week": [.ru: "НА ЭТОЙ НЕДЕЛЕ", .en: "THIS WEEK", .uz: "SHU HAFTA", .tr: "BU HAFTA", .kg: "БУЛ ЖУМАДА"],
        "history": [.ru: "История", .en: "History", .uz: "Tarix", .tr: "Geçmiş", .kg: "Тарых"],
        "workouts_label": [.ru: "тренировки", .en: "workouts", .uz: "mashg'ulot", .tr: "antrenman", .kg: "машыгуу"],
        "volume_label": [.ru: "объём", .en: "volume", .uz: "hajm", .tr: "hacim", .kg: "көлөм"],
        "streak_label": [.ru: "дней подряд", .en: "day streak", .uz: "ketma-ket", .tr: "gün seri", .kg: "күн катары"],
        "checker_title": [.ru: "Посещаемость и цель", .en: "Check-in & streak", .uz: "Davomat va maqsad", .tr: "Katılım ve hedef", .kg: "Катышуу жана максат"],
        "awards_label": [.ru: "наград", .en: "awards", .uz: "mukofot", .tr: "ödül", .kg: "сыйлык"],
        "personal_records": [.ru: "Личные рекорды", .en: "Personal records", .uz: "Shaxsiy rekordlar", .tr: "Kişisel rekorlar", .kg: "Жеке рекорддор"],
        "view_all": [.ru: "СМОТРЕТЬ", .en: "VIEW ALL", .uz: "KO'RISH", .tr: "TÜMÜ", .kg: "КӨРҮҮ"],
        "next_workout": [.ru: "СЛЕДУЮЩАЯ ТРЕНИРОВКА", .en: "NEXT WORKOUT", .uz: "KEYINGI MASHG'ULOT", .tr: "SONRAKİ ANTRENMAN", .kg: "КИЙИНКИ МАШЫГУУ"],
        "open_plan": [.ru: "Открыть план", .en: "Open plan", .uz: "Rejani ochish", .tr: "Planı aç", .kg: "Планды ачуу"],
        "start_workout": [.ru: "Начать тренировку →", .en: "Start workout →", .uz: "Boshlash →", .tr: "Antrenmana başla →", .kg: "Баштоо →"],
        "paused_banner_badge": [.ru: "НЕЗАВЕРШЁННАЯ ТРЕНИРОВКА", .en: "PAUSED WORKOUT", .uz: "TO'XTATILGAN MASHG'ULOT", .tr: "DURAKLATILAN ANTRENMAN", .kg: "ТОКТОТУЛГАН МАШЫГУУ"],
        "resume_cta": [.ru: "Продолжить →", .en: "Resume →", .uz: "Davom ettirish →", .tr: "Devam et →", .kg: "Улантуу →"],
        "discard_cta": [.ru: "Сбросить", .en: "Discard", .uz: "Bekor qilish", .tr: "Sil", .kg: "Жокко чыгаруу"],

        "plan_subtitle": [.ru: "ПРОГРАММА ТРЕНИРОВОК", .en: "TRAINING SCHEDULE", .uz: "MASHG'ULOT JADVALI", .tr: "ANTRENMAN PROGRAMI", .kg: "МАШЫГУУ ГРАФИГИ"],
        "plan_title": [.ru: "Мой план", .en: "My Plan", .uz: "Mening rejam", .tr: "Planım", .kg: "Менин планым"],
        "new_set": [.ru: "Сет", .en: "Set", .uz: "Set", .tr: "Set", .kg: "Сет"],
        "my_sets": [.ru: "МОИ СЕТЫ", .en: "MY SETS", .uz: "MENING SETLARIM", .tr: "SETLERİM", .kg: "МЕНИН СЕТТЕРИМ"],
        "sets_hint": [.ru: "Перетащи на день или нажми «В день →»", .en: "Drag onto a day or tap “To day →”", .uz: "Kunga torting yoki «Kunga →» bosing", .tr: "Güne sürükle veya “Güne →” dokun", .kg: "Күнгө сүйрөңүз же «Күнгө →» басыңыз"],
        "to_day": [.ru: "В день →", .en: "To day →", .uz: "Kunga →", .tr: "Güne →", .kg: "Күнгө →"],
        "save_plan": [.ru: "СОХРАНИТЬ ПЛАН", .en: "SAVE PLAN", .uz: "REJANI SAQLASH", .tr: "PLANI KAYDET", .kg: "ПЛАНДЫ САКТОО"],
        "plan_saved": [.ru: "План сохранён ✓", .en: "Plan saved ✓", .uz: "Reja saqlandi ✓", .tr: "Plan kaydedildi ✓", .kg: "План сакталды ✓"],
        "rest_day": [.ru: "День отдыха", .en: "Rest day", .uz: "Dam olish kuni", .tr: "Dinlenme günü", .kg: "Эс алуу күнү"],
        "done_badge": [.ru: "Выполнено", .en: "Done", .uz: "Bajarildi", .tr: "Tamamlandı", .kg: "Аткарылды"],
        "add_exercise": [.ru: "Добавить упражнение", .en: "Add exercise", .uz: "Mashq qo'shish", .tr: "Egzersiz ekle", .kg: "Көнүгүү кошуу"],
        "make_rest_day": [.ru: "Сделать днём отдыха", .en: "Set as rest day", .uz: "Dam olish kuni qilish", .tr: "Dinlenme günü yap", .kg: "Эс алуу күнү кылуу"],
        "start_short": [.ru: "Начать", .en: "Start", .uz: "Boshlash", .tr: "Başla", .kg: "Баштоо"],

        "records_subtitle": [.ru: "ТВОЙ ПРОГРЕСС", .en: "YOUR PROGRESS", .uz: "SIZNING NATIJANGIZ", .tr: "GELİŞİMİN", .kg: "СЕНИН ПРОГРЕССИҢ"],
        "records_title": [.ru: "Личные рекорды", .en: "Personal Records", .uz: "Shaxsiy rekordlar", .tr: "Kişisel Rekorlar", .kg: "Жеке рекорддор"],
        "exercise_btn": [.ru: "Упражнение", .en: "Exercise", .uz: "Mashq", .tr: "Egzersiz", .kg: "Көнүгүү"],

        "nutrition_subtitle": [.ru: "БАЛАНС ДНЯ", .en: "DAILY BALANCE", .uz: "KUNLIK BALANS", .tr: "GÜNLÜK DENGE", .kg: "КҮНДҮК БАЛАНС"],
        "nutrition_title": [.ru: "Питание", .en: "Nutrition", .uz: "Ovqatlanish", .tr: "Beslenme", .kg: "Тамактануу"],
        "meal_btn": [.ru: "Приём", .en: "Meal", .uz: "Ovqat", .tr: "Öğün", .kg: "Тамак"],
        "meal_breakfast": [.ru: "Завтрак", .en: "Breakfast", .uz: "Nonushta", .tr: "Kahvaltı", .kg: "Эртең мененки"],
        "meal_lunch": [.ru: "Обед", .en: "Lunch", .uz: "Tushlik", .tr: "Öğle", .kg: "Түшкү"],
        "meal_snack": [.ru: "Перекус", .en: "Snack", .uz: "Tamaddi", .tr: "Ara öğün", .kg: "Жеңил тамак"],
        "meal_dinner": [.ru: "Ужин", .en: "Dinner", .uz: "Kechki ovqat", .tr: "Akşam", .kg: "Кечки"],
        "fav_recent_title": [.ru: "МОИ ЛЮБИМЫЕ И НЕДАВНИЕ", .en: "FAVORITES & RECENT", .uz: "SEVIMLI VA SO'NGGI", .tr: "FAVORİLER VE SON", .kg: "СҮЙҮКТҮҮ ЖАНА АКЫРКЫ"],
        "save_to_fav": [.ru: "Сохранить в любимые", .en: "Save to favorites", .uz: "Sevimlilarga saqlash", .tr: "Favorilere kaydet", .kg: "Сүйүктүүлөргө сактоо"],
        "remaining_kcal": [.ru: "Осталось", .en: "Left", .uz: "Qoldi", .tr: "Kalan", .kg: "Калды"],
        "protein": [.ru: "Белки", .en: "Protein", .uz: "Oqsil", .tr: "Protein", .kg: "Белок"],
        "fat": [.ru: "Жиры", .en: "Fat", .uz: "Yog'", .tr: "Yağ", .kg: "Май"],
        "carbs": [.ru: "Углеводы", .en: "Carbs", .uz: "Uglevod", .tr: "Karb.", .kg: "Углевод"],
        "empty_meals": [.ru: "Пока нет приёмов пищи за сегодня. Добавь первый, и он запомнится в недавних.", .en: "No meals logged today. Add your first meal to save it in recents.", .uz: "Bugun ovqat kiritilmagan. Birinchisini qo'shing.", .tr: "Bugün öğün yok. İlk öğününü ekle.", .kg: "Бүгүн тамак кошулган эмес. Биринчисин кош."],

        "music_subtitle": [.ru: "ЛОКАЛЬНАЯ БИБЛИОТЕКА", .en: "LOCAL LIBRARY", .uz: "MAHALLIY KUTUBXONA", .tr: "YEREL KÜTÜPHANE", .kg: "ЖЕРГИЛИКТҮҮ КИТЕПКАНА"],
        "music_title": [.ru: "Музыка", .en: "Music", .uz: "Musiqa", .tr: "Müzik", .kg: "Музыка"],
        "files_btn": [.ru: "Файлы", .en: "Files", .uz: "Fayllar", .tr: "Dosyalar", .kg: "Файлдар"],
        "filter_all": [.ru: "Все", .en: "All", .uz: "Barchasi", .tr: "Tümü", .kg: "Баары"],
        "filter_favorites": [.ru: "Избранное", .en: "Favorites", .uz: "Sevimli", .tr: "Favoriler", .kg: "Тандалган"],
        "filter_recent": [.ru: "Недавние", .en: "Recent", .uz: "So'nggi", .tr: "Son", .kg: "Акыркы"],
        "filter_alpha": [.ru: "А–Я", .en: "A–Z", .uz: "A–Z", .tr: "A–Z", .kg: "А–Я"],
        "scroll_to_current": [.ru: "К текущему", .en: "Current", .uz: "Joriyga", .tr: "Çalan", .kg: "Учурдагыга"],
        "search_music": [.ru: "Поиск трека или исполнителя...", .en: "Search track or artist...", .uz: "Trek yoki ijrochi qidirish...", .tr: "Şarkı veya sanatçı ara...", .kg: "Ыр же аткаруучу издөө..."],
        "empty_music_title": [.ru: "Добавь свою музыку", .en: "Add your music", .uz: "Musiqangizni qo'shing", .tr: "Müziğini ekle", .kg: "Музыкаңды кош"],
        "pick_audio_files": [.ru: "Выбрать аудиофайлы", .en: "Choose audio files", .uz: "Audio fayllarni tanlash", .tr: "Ses dosyaları seç", .kg: "Аудио файлдарды тандоо"],

        "settings_title": [.ru: "Настройки", .en: "Settings", .uz: "Sozlamalar", .tr: "Ayarlar", .kg: "Орнотуулар"],
        "edit_profile": [.ru: "Изменить профиль", .en: "Edit profile", .uz: "Profilni tahrirlash", .tr: "Profili düzenle", .kg: "Профилди өзгөртүү"],
        "app_language": [.ru: "Язык приложения", .en: "App language", .uz: "Ilova tili", .tr: "Uygulama dili", .kg: "Колдонмо тили"],
        "units": [.ru: "Единицы измерения", .en: "Units", .uz: "O'lchov birliklari", .tr: "Birimler", .kg: "Чен бирдиктери"],
        "theme": [.ru: "Тема оформления", .en: "Appearance", .uz: "Mavzu", .tr: "Tema", .kg: "Тема"],
        "theme_dark": [.ru: "Тёмная", .en: "Dark", .uz: "Qorong'i", .tr: "Koyu", .kg: "Караңгы"],
        "theme_light": [.ru: "Светлая", .en: "Light", .uz: "Yorug'", .tr: "Açık", .kg: "Жарык"],
        "theme_system": [.ru: "Системная", .en: "System", .uz: "Tizimli", .tr: "Sistem", .kg: "Системалык"],
        "reminders": [.ru: "Напоминания", .en: "Reminders", .uz: "Eslatmalar", .tr: "Hatırlatıcılar", .kg: "Эскертүүлөр"],
        "local_storage": [.ru: "Локальное хранилище", .en: "Local storage", .uz: "Mahalliy xotira", .tr: "Yerel depolama", .kg: "Жергиликтүү сактагыч"],
        "goal_bulk": [.ru: "Набор массы", .en: "Bulk", .uz: "Massa olish", .tr: "Hacim", .kg: "Салмак кошуу"],
        "goal_cut": [.ru: "Похудение", .en: "Cut", .uz: "Ozish", .tr: "Definisyon", .kg: "Арыктоо"],
        "goal_maintain": [.ru: "Поддержание", .en: "Maintain", .uz: "Saqlash", .tr: "Koruma", .kg: "Сактоо"],

        "award_streak_7_t": [.ru: "7 дней подряд", .en: "7-day streak", .uz: "7 kun ketma-ket", .tr: "7 günlük seri", .kg: "7 күн катары"],
        "award_streak_7_d": [.ru: "Заходи неделю без пропусков", .en: "Check in for a full week", .tr: "Bir hafta aralıksız gir", .uz: "Bir hafta kiring", .kg: "Бир жума катары кир"],
        "award_streak_14_t": [.ru: "14 дней подряд", .en: "14-day streak", .uz: "14 kun ketma-ket", .tr: "14 günlük seri", .kg: "14 күн катары"],
        "award_streak_14_d": [.ru: "Две недели стабильности", .en: "Two weeks of consistency", .uz: "Ikki hafta barqarorlik", .tr: "İki hafta istikrar", .kg: "Эки жума туруктуулук"],
        "award_streak_30_t": [.ru: "30 дней подряд", .en: "30-day streak", .uz: "30 kun ketma-ket", .tr: "30 günlük seri", .kg: "30 күн катары"],
        "award_streak_30_d": [.ru: "Месяц железной дисциплины", .en: "A full month of iron habit", .uz: "Bir oy temir intizom", .tr: "Bir ay demir disiplin", .kg: "Бир ай темир тартип"],
        "award_first_workout_t": [.ru: "Первый старт", .en: "First workout", .uz: "Birinchi mashg'ulot", .tr: "İlk antrenman", .kg: "Биринчи машыгуу"],
        "award_first_workout_d": [.ru: "Заверши первую тренировку", .en: "Complete your first session", .uz: "Birinchi mashg'ulotni tugating", .tr: "İlk antrenmanını bitir", .kg: "Биринчи машыгууну бүтүр"],
        "award_first_pr_t": [.ru: "Новый рекорд", .en: "New PR", .uz: "Yangi rekord", .tr: "Yeni rekor", .kg: "Жаңы рекорд"],
        "award_first_pr_d": [.ru: "Обнови личный рекорд в упражнении", .en: "Beat a personal record", .uz: "Shaxsiy rekordni yangilang", .tr: "Kişisel rekorunu kır", .kg: "Жеке рекордду жаңырт"],
        "award_vol_10k_t": [.ru: "10 000 кг тоннаж", .en: "10,000 kg club", .uz: "10 000 kg hajm", .tr: "10.000 kg hacim", .kg: "10 000 кг көлөм"],
        "award_vol_10k_d": [.ru: "Набери суммарный объём 10 тонн", .en: "Lift 10 tons cumulative volume", .uz: "Jami 10 tonna ko'taring", .tr: "Toplam 10 ton kaldır", .kg: "Жалпы 10 тонна көтөр"],

        "exit_workout_title": [.ru: "Прервать тренировку?", .en: "Pause workout?", .uz: "Mashg'ulotni to'xtatish?", .tr: "Antrenman duraklatılsın mı?", .kg: "Машыгууну токтотуу?"],
        "pause_and_exit": [.ru: "Пауза и выйти", .en: "Pause & exit", .uz: "Pauza va chiqish", .tr: "Duraklat ve çık", .kg: "Тыныгуу жана чыгуу"],
        "continue_btn": [.ru: "Продолжить", .en: "Continue", .uz: "Davom etish", .tr: "Devam et", .kg: "Улантуу"],
        "finish_workout": [.ru: "Завершить тренировку", .en: "Finish workout", .uz: "Tugatish", .tr: "Antrenmanı bitir", .kg: "Аяктоо"],
    ]
}
