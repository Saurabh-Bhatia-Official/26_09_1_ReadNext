import 'dart:convert';

class AppUserModel {
  const AppUserModel({
    required this.id,
    required this.username,
    required this.displayName,
    required this.role,
    required this.plan,
    required this.isDemo,
    required this.createdAt,
    required this.updatedAt,
    this.version = 1,
  });

  final String id;
  final String username;
  final String displayName;
  final String role;
  final String plan;
  final bool isDemo;
  final int createdAt;
  final int updatedAt;
  final int version;

  bool get isPro => plan.toUpperCase() == 'PRO';
  bool get isAdmin =>
      role.toUpperCase() == 'ADMIN' || role.toUpperCase() == 'ENTERPRISE_ADMIN';

  AppUserModel copyWith({
    String? displayName,
    String? role,
    String? plan,
    int? updatedAt,
    int? version,
  }) => AppUserModel(
    id: id,
    username: username,
    displayName: displayName ?? this.displayName,
    role: role ?? this.role,
    plan: plan ?? this.plan,
    isDemo: isDemo,
    createdAt: createdAt,
    updatedAt: updatedAt ?? this.updatedAt,
    version: version ?? this.version,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'username': username,
    'displayName': displayName,
    'role': role,
    'plan': plan,
    'demo': isDemo,
    'createdAt': createdAt,
    'updatedAt': updatedAt,
    'version': version,
  };

  factory AppUserModel.fromJson(Map<String, dynamic> json) => AppUserModel(
    id: json['id'] as String,
    username: json['username'] as String,
    displayName:
        (json['displayName'] as String?) ?? (json['username'] as String),
    role: (json['role'] as String?) ?? 'USER',
    plan: (json['plan'] as String?) ?? 'FREE',
    isDemo: json['demo'] == true || json['is_demo'] == 1,
    createdAt:
        (json['createdAt'] as num?)?.toInt() ??
        (json['created_at'] as num?)?.toInt() ??
        0,
    updatedAt:
        (json['updatedAt'] as num?)?.toInt() ??
        (json['updated_at'] as num?)?.toInt() ??
        0,
    version: (json['version'] as num?)?.toInt() ?? 1,
  );
}

class FolderModel {
  const FolderModel({
    required this.id,
    required this.userId,
    this.parentId,
    required this.name,
    required this.color,
    required this.createdAt,
    required this.updatedAt,
    this.deletedAt,
    this.version = 1,
    this.syncStatus = 'PENDING',
  });

  final String id;
  final String userId;
  final String? parentId;
  final String name;
  final int color;
  final int createdAt;
  final int updatedAt;
  final int? deletedAt;
  final int version;
  final String syncStatus;

  FolderModel copyWith({
    String? name,
    String? parentId,
    int? color,
    int? updatedAt,
    int? deletedAt,
    int? version,
    String? syncStatus,
  }) => FolderModel(
    id: id,
    userId: userId,
    parentId: parentId ?? this.parentId,
    name: name ?? this.name,
    color: color ?? this.color,
    createdAt: createdAt,
    updatedAt: updatedAt ?? this.updatedAt,
    deletedAt: deletedAt ?? this.deletedAt,
    version: version ?? this.version,
    syncStatus: syncStatus ?? this.syncStatus,
  );

  Map<String, dynamic> toSyncJson() => {
    'id': id,
    'parentId': parentId,
    'name': name,
    'color': color,
    'createdAt': createdAt,
    'updatedAt': updatedAt,
    'deletedAt': deletedAt,
    'version': version,
  };
}

class DocumentModel {
  const DocumentModel({
    required this.id,
    required this.userId,
    this.folderId,
    required this.title,
    required this.fileName,
    this.localPath,
    required this.storageKey,
    required this.fileSize,
    required this.pageCount,
    this.checksum,
    this.isFavorite = false,
    this.isPinned = false,
    this.lastPage = 1,
    this.readingProgress = 0.0,
    this.lastOpenedAt,
    this.isEncrypted = false,
    this.hasPassword = false,
    this.passwordHint,
    this.permissionsJson,
    this.cloudBackedUp = false,
    this.cloudObjectKey,
    this.tagIds = const [],
    required this.createdAt,
    required this.updatedAt,
    this.deletedAt,
    this.version = 1,
    this.syncStatus = 'PENDING',
  });

  final String id;
  final String userId;
  final String? folderId;
  final String title;
  final String fileName;
  final String? localPath;
  final String storageKey;
  final int fileSize;
  final int pageCount;
  final String? checksum;
  final bool isFavorite;
  final bool isPinned;
  final int lastPage;
  final double readingProgress;
  final int? lastOpenedAt;
  final bool isEncrypted;
  final bool hasPassword;
  final String? passwordHint;
  final String? permissionsJson;
  final bool cloudBackedUp;
  final String? cloudObjectKey;
  final List<String> tagIds;
  final int createdAt;
  final int updatedAt;
  final int? deletedAt;
  final int version;
  final String syncStatus;

  DocumentModel copyWith({
    String? folderId,
    bool clearFolder = false,
    String? title,
    String? fileName,
    String? localPath,
    String? storageKey,
    int? fileSize,
    int? pageCount,
    String? checksum,
    bool? isFavorite,
    bool? isPinned,
    int? lastPage,
    double? readingProgress,
    int? lastOpenedAt,
    bool clearLastOpenedAt = false,
    bool? isEncrypted,
    bool? hasPassword,
    String? passwordHint,
    String? permissionsJson,
    bool? cloudBackedUp,
    String? cloudObjectKey,
    bool clearCloudObjectKey = false,
    List<String>? tagIds,
    int? updatedAt,
    int? deletedAt,
    bool clearDeleted = false,
    int? version,
    String? syncStatus,
  }) => DocumentModel(
    id: id,
    userId: userId,
    folderId: clearFolder ? null : (folderId ?? this.folderId),
    title: title ?? this.title,
    fileName: fileName ?? this.fileName,
    localPath: localPath ?? this.localPath,
    storageKey: storageKey ?? this.storageKey,
    fileSize: fileSize ?? this.fileSize,
    pageCount: pageCount ?? this.pageCount,
    checksum: checksum ?? this.checksum,
    isFavorite: isFavorite ?? this.isFavorite,
    isPinned: isPinned ?? this.isPinned,
    lastPage: lastPage ?? this.lastPage,
    readingProgress: readingProgress ?? this.readingProgress,
    lastOpenedAt: clearLastOpenedAt
        ? null
        : (lastOpenedAt ?? this.lastOpenedAt),
    isEncrypted: isEncrypted ?? this.isEncrypted,
    hasPassword: hasPassword ?? this.hasPassword,
    passwordHint: passwordHint ?? this.passwordHint,
    permissionsJson: permissionsJson ?? this.permissionsJson,
    cloudBackedUp: cloudBackedUp ?? this.cloudBackedUp,
    cloudObjectKey: clearCloudObjectKey
        ? null
        : (cloudObjectKey ?? this.cloudObjectKey),
    tagIds: tagIds ?? this.tagIds,
    createdAt: createdAt,
    updatedAt: updatedAt ?? this.updatedAt,
    deletedAt: clearDeleted ? null : (deletedAt ?? this.deletedAt),
    version: version ?? this.version,
    syncStatus: syncStatus ?? this.syncStatus,
  );

  Map<String, dynamic> toSyncJson() => {
    'id': id,
    'folderId': folderId,
    'title': title,
    'fileName': fileName,
    'storageKey': storageKey,
    'fileSize': fileSize,
    'pageCount': pageCount,
    'checksum': checksum,
    'favorite': isFavorite,
    'pinned': isPinned,
    'lastPage': lastPage,
    'readingProgress': readingProgress,
    'lastOpenedAt': lastOpenedAt,
    'encrypted': isEncrypted,
    'hasPassword': hasPassword,
    'passwordHint': passwordHint,
    'permissionsJson': permissionsJson,
    'cloudBackedUp': cloudBackedUp,
    'cloudObjectKey': cloudObjectKey,
    'tagIds': tagIds,
    'createdAt': createdAt,
    'updatedAt': updatedAt,
    'deletedAt': deletedAt,
    'version': version,
  };
}

class TagModel {
  const TagModel({
    required this.id,
    required this.userId,
    required this.name,
    required this.category,
    required this.color,
    required this.createdAt,
    required this.updatedAt,
    this.deletedAt,
    this.version = 1,
  });

  final String id;
  final String userId;
  final String name;
  final String category;
  final int color;
  final int createdAt;
  final int updatedAt;
  final int? deletedAt;
  final int version;

  Map<String, dynamic> toSyncJson() => {
    'id': id,
    'name': name,
    'category': category,
    'color': color,
    'createdAt': createdAt,
    'updatedAt': updatedAt,
    'deletedAt': deletedAt,
    'version': version,
  };
}

class BookmarkModel {
  const BookmarkModel({
    required this.id,
    required this.userId,
    required this.documentId,
    required this.pageNumber,
    required this.title,
    this.note,
    required this.createdAt,
    required this.updatedAt,
    this.deletedAt,
    this.version = 1,
  });

  final String id;
  final String userId;
  final String documentId;
  final int pageNumber;
  final String title;
  final String? note;
  final int createdAt;
  final int updatedAt;
  final int? deletedAt;
  final int version;

  Map<String, dynamic> toSyncJson() => {
    'id': id,
    'documentId': documentId,
    'pageNumber': pageNumber,
    'title': title,
    'note': note,
    'createdAt': createdAt,
    'updatedAt': updatedAt,
    'deletedAt': deletedAt,
    'version': version,
  };
}

class AnnotationModel {
  const AnnotationModel({
    required this.id,
    required this.userId,
    required this.documentId,
    required this.pageNumber,
    required this.type,
    required this.color,
    this.strokeWidth = 2.5,
    this.boundsJson,
    this.pointsJson,
    this.content,
    this.author,
    required this.createdAt,
    required this.updatedAt,
    this.deletedAt,
    this.version = 1,
  });

  final String id;
  final String userId;
  final String documentId;
  final int pageNumber;
  final String
  type; // highlight, underline, note, comment, drawing, line, rect, circle, stamp, signature, redaction, form_field
  final int color;
  final double strokeWidth;
  final String? boundsJson;
  final String? pointsJson;
  final String? content;
  final String? author;
  final int createdAt;
  final int updatedAt;
  final int? deletedAt;
  final int version;

  List<Map<String, double>> get decodedPoints {
    if (pointsJson == null || pointsJson!.isEmpty) return const [];
    try {
      final list = jsonDecode(pointsJson!) as List<dynamic>;
      return list
          .map(
            (e) => {
              'x': ((e as Map)['x'] as num).toDouble(),
              'y': (e['y'] as num).toDouble(),
            },
          )
          .toList();
    } catch (_) {
      return const [];
    }
  }

  Map<String, double>? get decodedBounds {
    if (boundsJson == null || boundsJson!.isEmpty) return null;
    try {
      final map = jsonDecode(boundsJson!) as Map<String, dynamic>;
      return map.map((k, v) => MapEntry(k, (v as num).toDouble()));
    } catch (_) {
      return null;
    }
  }

  Map<String, dynamic> toSyncJson() => {
    'id': id,
    'documentId': documentId,
    'pageNumber': pageNumber,
    'type': type,
    'color': color,
    'strokeWidth': strokeWidth,
    'boundsJson': boundsJson,
    'pointsJson': pointsJson,
    'content': content,
    'author': author,
    'createdAt': createdAt,
    'updatedAt': updatedAt,
    'deletedAt': deletedAt,
    'version': version,
  };
}

class NoteModel {
  const NoteModel({
    required this.id,
    required this.userId,
    required this.title,
    required this.content,
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final String userId;
  final String title;
  final String content;
  final int createdAt;
  final int updatedAt;
}

class DocumentNoteModel {
  const DocumentNoteModel({
    required this.id,
    required this.userId,
    required this.documentId,
    this.pageNumber = 1,
    required this.title,
    required this.content,
    required this.createdAt,
    required this.updatedAt,
    this.deletedAt,
    this.version = 1,
  });

  final String id;
  final String userId;
  final String documentId;
  final int pageNumber;
  final String title;
  final String content;
  final int createdAt;
  final int updatedAt;
  final int? deletedAt;
  final int version;

  Map<String, dynamic> toSyncJson() => {
    'id': id,
    'documentId': documentId,
    'pageNumber': pageNumber,
    'title': title,
    'content': content,
    'createdAt': createdAt,
    'updatedAt': updatedAt,
    'deletedAt': deletedAt,
    'version': version,
  };
}

class ReadingGoalModel {
  const ReadingGoalModel({
    required this.id,
    required this.userId,
    this.dailyPagesTarget = 20,
    this.dailyMinutesTarget = 30,
    this.weeklyDocsTarget = 3,
    this.reminderEnabled = false,
    this.reminderHour = 20,
    this.reminderMinute = 0,
    required this.updatedAt,
    this.version = 1,
  });

  final String id;
  final String userId;
  final int dailyPagesTarget;
  final int dailyMinutesTarget;
  final int weeklyDocsTarget;
  final bool reminderEnabled;
  final int reminderHour;
  final int reminderMinute;
  final int updatedAt;
  final int version;

  ReadingGoalModel copyWith({
    int? dailyPagesTarget,
    int? dailyMinutesTarget,
    int? weeklyDocsTarget,
    bool? reminderEnabled,
    int? reminderHour,
    int? reminderMinute,
    int? updatedAt,
    int? version,
  }) => ReadingGoalModel(
    id: id,
    userId: userId,
    dailyPagesTarget: dailyPagesTarget ?? this.dailyPagesTarget,
    dailyMinutesTarget: dailyMinutesTarget ?? this.dailyMinutesTarget,
    weeklyDocsTarget: weeklyDocsTarget ?? this.weeklyDocsTarget,
    reminderEnabled: reminderEnabled ?? this.reminderEnabled,
    reminderHour: reminderHour ?? this.reminderHour,
    reminderMinute: reminderMinute ?? this.reminderMinute,
    updatedAt: updatedAt ?? this.updatedAt,
    version: version ?? this.version,
  );

  Map<String, dynamic> toSyncJson() => {
    'id': id,
    'dailyPagesTarget': dailyPagesTarget,
    'dailyMinutesTarget': dailyMinutesTarget,
    'weeklyDocsTarget': weeklyDocsTarget,
    'reminderEnabled': reminderEnabled,
    'reminderHour': reminderHour,
    'reminderMinute': reminderMinute,
    'updatedAt': updatedAt,
    'version': version,
  };
}

class ReadingSessionModel {
  const ReadingSessionModel({
    required this.id,
    required this.userId,
    this.documentId,
    required this.activityDate,
    this.pagesRead = 0,
    this.secondsSpent = 0,
    required this.updatedAt,
  });

  final String id;
  final String userId;
  final String? documentId;
  final String activityDate; // yyyy-MM-dd
  final int pagesRead;
  final int secondsSpent;
  final int updatedAt;

  Map<String, dynamic> toSyncJson() => {
    'id': id,
    'documentId': documentId,
    'activityDate': activityDate,
    'pagesRead': pagesRead,
    'secondsSpent': secondsSpent,
    'updatedAt': updatedAt,
  };
}

class OperationHistoryModel {
  const OperationHistoryModel({
    required this.id,
    required this.userId,
    this.documentId,
    required this.operationType,
    required this.inputSummary,
    this.outputPath,
    this.outputSize = 0,
    required this.status,
    this.durationMs = 0,
    this.detailsJson,
    required this.createdAt,
  });

  final String id;
  final String userId;
  final String? documentId;
  final String operationType;
  final String inputSummary;
  final String? outputPath;
  final int outputSize;
  final String status;
  final int durationMs;
  final String? detailsJson;
  final int createdAt;
}

class SubscriptionModel {
  const SubscriptionModel({
    required this.id,
    required this.userId,
    required this.plan,
    required this.status,
    required this.startedAt,
    this.expiresAt,
    this.paymentRef,
    this.amountCents = 0,
    required this.updatedAt,
  });

  final String id;
  final String userId;
  final String plan;
  final String status;
  final int startedAt;
  final int? expiresAt;
  final String? paymentRef;
  final int amountCents;
  final int updatedAt;

  bool get isPro =>
      plan.toUpperCase() == 'PRO' && status.toUpperCase() == 'ACTIVE';
}

class SubscriptionHistoryModel {
  const SubscriptionHistoryModel({
    required this.id,
    required this.userId,
    required this.fromPlan,
    required this.toPlan,
    required this.status,
    this.paymentRef,
    this.amountCents = 0,
    this.note,
    required this.createdAt,
  });

  final String id;
  final String userId;
  final String fromPlan;
  final String toPlan;
  final String status;
  final String? paymentRef;
  final int amountCents;
  final String? note;
  final int createdAt;
}

class WorkspaceModel {
  const WorkspaceModel({
    required this.id,
    required this.ownerId,
    required this.name,
    this.description,
    this.storageLimitMb = 10240,
    this.storageUsedBytes = 0,
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final String ownerId;
  final String name;
  final String? description;
  final int storageLimitMb;
  final int storageUsedBytes;
  final int createdAt;
  final int updatedAt;
}

class CollaborationModel {
  const CollaborationModel({
    required this.id,
    this.workspaceId,
    this.documentId,
    required this.ownerId,
    required this.sharedWithUsername,
    required this.permission,
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final String? workspaceId;
  final String? documentId;
  final String ownerId;
  final String sharedWithUsername;
  final String permission;
  final int createdAt;
  final int updatedAt;
}
