package com.readnext.util;

import java.util.List;
import java.util.stream.Stream;

public final class ModuleCatalog {
    private ModuleCatalog() {}

    public static final List<String> FREE_MODULES = List.of(
            "01_DASHBOARD", "02_RECENT_DOCUMENTS", "03_FOLDERS", "04_FAVORITES",
            "05_GLOBAL_SEARCH", "06_TAGS_CATEGORIES", "07_TRASH_RESTORE",
            "08_READER_SINGLE_PAGE", "09_READER_CONTINUOUS", "10_BOOK_VIEW_ZOOM",
            "11_FULLSCREEN_NIGHT", "12_BOOKMARKS", "13_TABLE_OF_CONTENTS",
            "14_PDF_TEXT_SEARCH", "15_TEXT_SELECTION_COPY", "16_HIGHLIGHTS",
            "17_NOTES_COMMENTS", "18_DRAW_SHAPES", "19_STAMPS",
            "20_MERGE_PDF", "21_SPLIT_PDF", "22_COMPRESS_PDF", "23_ROTATE_PDF",
            "24_EXTRACT_PAGES_IMAGES", "25_DELETE_REORDER_PAGES", "26_WATERMARK",
            "27_PAGE_NUMBERS_HEADER_FOOTER", "28_IMAGES_TO_PDF", "29_PDF_TO_IMAGES",
            "30_PASSWORD_PROTECT", "31_PERMISSIONS_ENCRYPTION", "32_OFFLINE_MODE",
            "33_ATTACHMENTS_SHARE", "34_SETTINGS_SECURITY", "35_EXPORT_HISTORY"
    );

    public static final List<String> PRO_MODULES = List.of(
            "36_ADVANCED_PDF_EDITOR", "37_DIGITAL_SIGNATURE", "38_SMART_OCR",
            "39_PDF_TO_OFFICE", "40_COMPARE_PDFS", "41_REPAIR_PDF",
            "42_BATCH_PROCESS", "43_FORMS", "44_REDACT_SECURE_PRO",
            "45_ADVANCED_CONVERT_LAYOUT", "46_CLOUD_WORKSPACE_BACKUP",
            "47_COLLABORATION_SHARING", "48_ADVANCED_ANALYTICS",
            "49_ADVANCED_CUSTOMIZATION", "50_ENTERPRISE_TOOLS"
    );

    public static List<String> unlockedForPlan(String plan) {
        if ("PRO".equalsIgnoreCase(plan)) {
            return Stream.concat(FREE_MODULES.stream(), PRO_MODULES.stream()).toList();
        }
        return FREE_MODULES;
    }
}
