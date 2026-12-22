package com.readnext.service.impl;

import com.fasterxml.jackson.databind.ObjectMapper;
import com.readnext.dto.LibraryDtos;
import com.readnext.dto.SyncDtos;
import com.readnext.entity.*;
import com.readnext.mapper.EntityMapper;
import com.readnext.repository.*;
import com.readnext.service.SyncService;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.time.Instant;
import java.util.*;

@Service
public class SyncServiceImpl implements SyncService {
    private final FolderRepository folderRepository;
    private final DocumentRepository documentRepository;
    private final DocumentFileRepository documentFileRepository;
    private final TagRepository tagRepository;
    private final DocumentTagRepository documentTagRepository;
    private final BookmarkRepository bookmarkRepository;
    private final AnnotationRepository annotationRepository;
    private final DocumentNoteRepository documentNoteRepository;
    private final ReadingGoalRepository readingGoalRepository;
    private final ReadingSessionRepository readingSessionRepository;
    private final ObjectMapper objectMapper;

    public SyncServiceImpl(
            FolderRepository folderRepository,
            DocumentRepository documentRepository,
            DocumentFileRepository documentFileRepository,
            TagRepository tagRepository,
            DocumentTagRepository documentTagRepository,
            BookmarkRepository bookmarkRepository,
            AnnotationRepository annotationRepository,
            DocumentNoteRepository documentNoteRepository,
            ReadingGoalRepository readingGoalRepository,
            ReadingSessionRepository readingSessionRepository,
            ObjectMapper objectMapper
    ) {
        this.folderRepository = folderRepository;
        this.documentRepository = documentRepository;
        this.documentFileRepository = documentFileRepository;
        this.tagRepository = tagRepository;
        this.documentTagRepository = documentTagRepository;
        this.bookmarkRepository = bookmarkRepository;
        this.annotationRepository = annotationRepository;
        this.documentNoteRepository = documentNoteRepository;
        this.readingGoalRepository = readingGoalRepository;
        this.readingSessionRepository = readingSessionRepository;
        this.objectMapper = objectMapper;
    }

    @Override
    @Transactional
    public SyncDtos.SyncPushResponse pushChanges(String userId, SyncDtos.SyncPushRequest request) {
        long now = Instant.now().toEpochMilli();
        List<SyncDtos.SyncChangeItem> rawChanges = request.changes() != null ? request.changes() : List.of();
        List<SyncDtos.SyncChangeItem> changes = rawChanges.stream()
                .sorted(Comparator.comparingInt(c -> entityOrder(c.entityType())))
                .toList();
        List<SyncDtos.SyncConflict> conflicts = new ArrayList<>();
        List<String> appliedIds = new ArrayList<>();

        for (SyncDtos.SyncChangeItem item : changes) {
            boolean applied = switch (item.entityType().toLowerCase()) {
                case "folder" -> applyFolder(userId, item, now, conflicts);
                case "tag" -> applyTag(userId, item, now, conflicts);
                case "document" -> applyDocument(userId, item, now, conflicts);
                case "bookmark" -> applyBookmark(userId, item, now, conflicts);
                case "annotation" -> applyAnnotation(userId, item, now, conflicts);
                case "note" -> applyNote(userId, item, now, conflicts);
                case "reading_goal" -> applyReadingGoal(userId, item, now, conflicts);
                case "reading_session" -> applyReadingSession(userId, item, now);
                default -> false;
            };
            if (applied) {
                appliedIds.add(item.id());
            }
        }

        return new SyncDtos.SyncPushResponse(appliedIds.size(), conflicts.size(), now, conflicts, appliedIds);
    }

    private int entityOrder(String entityType) {
        if (entityType == null) return 99;
        return switch (entityType.toLowerCase()) {
            case "folder" -> 1;
            case "tag" -> 2;
            case "document" -> 3;
            case "bookmark" -> 4;
            case "annotation" -> 5;
            case "note" -> 6;
            case "reading_goal" -> 7;
            case "reading_session" -> 8;
            default -> 99;
        };
    }

    @Override
    public SyncDtos.SyncPullResponse pullChanges(String userId, long since) {
        long now = Instant.now().toEpochMilli();
        List<LibraryDtos.FolderDto> folders = folderRepository.findAllByUserIdAndUpdatedAtGreaterThan(userId, since)
                .stream().map(EntityMapper::toFolderDto).toList();
        List<LibraryDtos.DocumentDto> docs = documentRepository.findAllByUserIdAndUpdatedAtGreaterThan(userId, since)
                .stream()
                .map(d -> EntityMapper.toDocumentDto(
                        d,
                        documentTagRepository.findAllByIdDocumentId(d.getId()).stream()
                                .map(dt -> dt.getId().getTagId()).toList()
                ))
                .toList();
        List<LibraryDtos.TagDto> tags = tagRepository.findAllByUserIdAndUpdatedAtGreaterThan(userId, since)
                .stream().map(EntityMapper::toTagDto).toList();
        List<LibraryDtos.BookmarkDto> bookmarks = bookmarkRepository.findAllByUserIdAndUpdatedAtGreaterThan(userId, since)
                .stream().map(EntityMapper::toBookmarkDto).toList();
        List<LibraryDtos.AnnotationDto> annotations = annotationRepository.findAllByUserIdAndUpdatedAtGreaterThan(userId, since)
                .stream().map(EntityMapper::toAnnotationDto).toList();
        List<LibraryDtos.DocumentNoteDto> notes = documentNoteRepository.findAllByUserIdAndUpdatedAtGreaterThan(userId, since)
                .stream().map(EntityMapper::toDocumentNoteDto).toList();
        LibraryDtos.ReadingGoalDto readingGoal = readingGoalRepository.findByUserId(userId)
                .filter(g -> g.getUpdatedAt() > since)
                .map(EntityMapper::toReadingGoalDto)
                .orElse(null);
        List<LibraryDtos.ReadingSessionDto> readingSessions = readingSessionRepository
                .findAllByUserIdAndUpdatedAtGreaterThan(userId, since)
                .stream().map(EntityMapper::toReadingSessionDto).toList();
        List<String> availableFiles = documentFileRepository.findAllByUserId(userId)
                .stream().map(DocumentFileEntity::getDocumentId).toList();

        return new SyncDtos.SyncPullResponse(
                now, folders, docs, tags, bookmarks, annotations, notes, readingGoal, readingSessions, availableFiles
        );
    }

    private boolean applyFolder(String userId, SyncDtos.SyncChangeItem item, long now, List<SyncDtos.SyncConflict> conflicts) {
        Map<String, Object> p = item.payload() != null ? item.payload() : Map.of();
        String id = str(p.get("id"), item.id());
        FolderEntity existing = folderRepository.findByIdAndUserId(id, userId).orElse(null);

        if (existing != null && item.baseVersion() > 0 && existing.getVersion() > item.baseVersion()
                && existing.getUpdatedAt() > item.clientUpdatedAt()) {
            conflicts.add(conflict("folder", id, item.baseVersion(), existing.getVersion(), EntityMapper.toFolderDto(existing)));
            return false;
        }

        FolderEntity entity = existing != null ? existing : new FolderEntity();
        entity.setId(id);
        entity.setUserId(userId);
        entity.setParentId(strNullable(p.get("parentId")));
        entity.setName(str(p.get("name"), "Untitled Folder"));
        entity.setColor(lng(p.get("color"), 4280391411L));
        entity.setCreatedAt(lng(p.get("createdAt"), now));
        entity.setUpdatedAt(now);
        entity.setDeletedAt("DELETE".equalsIgnoreCase(item.operation()) ? Long.valueOf(now) : lngNullable(p.get("deletedAt")));
        entity.setVersion(existing == null ? 1L : existing.getVersion() + 1);
        folderRepository.save(entity);
        return true;
    }

    private boolean applyDocument(String userId, SyncDtos.SyncChangeItem item, long now, List<SyncDtos.SyncConflict> conflicts) {
        Map<String, Object> p = item.payload() != null ? item.payload() : Map.of();
        String id = str(p.get("id"), item.id());
        DocumentEntity existing = documentRepository.findByIdAndUserId(id, userId).orElse(null);

        if (existing != null && item.baseVersion() > 0 && existing.getVersion() > item.baseVersion()
                && existing.getUpdatedAt() > item.clientUpdatedAt()) {
            conflicts.add(conflict("document", id, item.baseVersion(), existing.getVersion(), EntityMapper.toDocumentDto(existing, List.of())));
            return false;
        }

        DocumentEntity entity = existing != null ? existing : new DocumentEntity();
        entity.setId(id);
        entity.setUserId(userId);
        entity.setFolderId(strNullable(p.get("folderId")));
        entity.setTitle(str(p.get("title"), "Untitled PDF"));
        entity.setFileName(str(p.get("fileName"), id + ".pdf"));
        entity.setStorageKey(str(p.get("storageKey"), id + ".pdf"));
        entity.setFileSize(lng(p.get("fileSize"), 0L));
        entity.setPageCount((int) lng(p.get("pageCount"), 1L));
        entity.setChecksum(strNullable(p.get("checksum")));
        entity.setFavorite(bool(p.get("favorite")));
        entity.setPinned(bool(p.get("pinned")));
        entity.setLastPage((int) Math.max(1L, lng(p.get("lastPage"), 1L)));
        entity.setReadingProgress(dbl(p.get("readingProgress"), 0.0));
        entity.setLastOpenedAt(lngNullable(p.get("lastOpenedAt")));
        entity.setEncrypted(bool(p.get("encrypted")));
        entity.setHasPassword(bool(p.get("hasPassword")));
        entity.setPasswordHint(strNullable(p.get("passwordHint")));
        entity.setPermissionsJson(strNullable(p.get("permissionsJson")));
        entity.setCloudBackedUp(bool(p.get("cloudBackedUp")));
        entity.setCloudObjectKey(strNullable(p.get("cloudObjectKey")));
        entity.setCreatedAt(lng(p.get("createdAt"), now));
        entity.setUpdatedAt(now);
        entity.setDeletedAt("DELETE".equalsIgnoreCase(item.operation()) ? Long.valueOf(now) : lngNullable(p.get("deletedAt")));
        entity.setVersion(existing == null ? 1L : existing.getVersion() + 1);
        documentRepository.save(entity);

        Object rawTagIds = p.get("tagIds");
        if (rawTagIds instanceof List<?> list) {
            documentTagRepository.deleteAllByIdDocumentId(id);
            documentTagRepository.flush();
            Set<String> seenTags = new LinkedHashSet<>();
            for (Object t : list) {
                if (t == null) continue;
                String tagId = String.valueOf(t);
                if (!seenTags.add(tagId)) continue;
                if (!tagRepository.existsById(tagId)) continue;
                DocumentTagEntity dt = new DocumentTagEntity();
                dt.setId(new DocumentTagEntity.DocumentTagId(id, tagId));
                dt.setCreatedAt(now);
                documentTagRepository.save(dt);
            }
        }
        return true;
    }

    private boolean applyTag(String userId, SyncDtos.SyncChangeItem item, long now, List<SyncDtos.SyncConflict> conflicts) {
        Map<String, Object> p = item.payload() != null ? item.payload() : Map.of();
        String id = str(p.get("id"), item.id());
        TagEntity existing = tagRepository.findByIdAndUserId(id, userId).orElse(null);

        if (existing != null && item.baseVersion() > 0 && existing.getVersion() > item.baseVersion()
                && existing.getUpdatedAt() > item.clientUpdatedAt()) {
            conflicts.add(conflict("tag", id, item.baseVersion(), existing.getVersion(), EntityMapper.toTagDto(existing)));
            return false;
        }

        TagEntity entity = existing != null ? existing : new TagEntity();
        entity.setId(id);
        entity.setUserId(userId);
        entity.setName(str(p.get("name"), "Tag"));
        entity.setCategory(str(p.get("category"), "General"));
        entity.setColor(lng(p.get("color"), 4280391411L));
        entity.setCreatedAt(lng(p.get("createdAt"), now));
        entity.setUpdatedAt(now);
        entity.setDeletedAt("DELETE".equalsIgnoreCase(item.operation()) ? Long.valueOf(now) : lngNullable(p.get("deletedAt")));
        entity.setVersion(existing == null ? 1L : existing.getVersion() + 1);
        tagRepository.save(entity);
        return true;
    }

    private boolean applyBookmark(String userId, SyncDtos.SyncChangeItem item, long now, List<SyncDtos.SyncConflict> conflicts) {
        Map<String, Object> p = item.payload() != null ? item.payload() : Map.of();
        String id = str(p.get("id"), item.id());
        BookmarkEntity existing = bookmarkRepository.findByIdAndUserId(id, userId).orElse(null);

        if (existing != null && item.baseVersion() > 0 && existing.getVersion() > item.baseVersion()
                && existing.getUpdatedAt() > item.clientUpdatedAt()) {
            conflicts.add(conflict("bookmark", id, item.baseVersion(), existing.getVersion(), EntityMapper.toBookmarkDto(existing)));
            return false;
        }

        BookmarkEntity entity = existing != null ? existing : new BookmarkEntity();
        String docId = existing != null ? existing.getDocumentId() : str(p.get("documentId"), "");
        if ("DELETE".equalsIgnoreCase(item.operation()) && existing == null) {
            return true;
        }
        if (docId.isBlank() || documentRepository.findByIdAndUserId(docId, userId).isEmpty()) {
            return true;
        }
        entity.setId(id);
        entity.setUserId(userId);
        entity.setDocumentId(docId);
        entity.setPageNumber((int) Math.max(1L, lng(p.get("pageNumber"), 1L)));
        entity.setTitle(str(p.get("title"), "Bookmark"));
        entity.setNote(strNullable(p.get("note")));
        entity.setCreatedAt(lng(p.get("createdAt"), now));
        entity.setUpdatedAt(now);
        entity.setDeletedAt("DELETE".equalsIgnoreCase(item.operation()) ? Long.valueOf(now) : lngNullable(p.get("deletedAt")));
        entity.setVersion(existing == null ? 1L : existing.getVersion() + 1);
        bookmarkRepository.save(entity);
        return true;
    }

    private boolean applyAnnotation(String userId, SyncDtos.SyncChangeItem item, long now, List<SyncDtos.SyncConflict> conflicts) {
        Map<String, Object> p = item.payload() != null ? item.payload() : Map.of();
        String id = str(p.get("id"), item.id());
        AnnotationEntity existing = annotationRepository.findByIdAndUserId(id, userId).orElse(null);

        if (existing != null && item.baseVersion() > 0 && existing.getVersion() > item.baseVersion()
                && existing.getUpdatedAt() > item.clientUpdatedAt()) {
            conflicts.add(conflict("annotation", id, item.baseVersion(), existing.getVersion(), EntityMapper.toAnnotationDto(existing)));
            return false;
        }

        AnnotationEntity entity = existing != null ? existing : new AnnotationEntity();
        String docId = existing != null ? existing.getDocumentId() : str(p.get("documentId"), "");
        if ("DELETE".equalsIgnoreCase(item.operation()) && existing == null) {
            return true;
        }
        if (docId.isBlank() || documentRepository.findByIdAndUserId(docId, userId).isEmpty()) {
            return true;
        }
        entity.setId(id);
        entity.setUserId(userId);
        entity.setDocumentId(docId);
        entity.setPageNumber((int) Math.max(0L, lng(p.get("pageNumber"), 0L)));
        entity.setType(str(p.get("type"), "note"));
        entity.setColor(lng(p.get("color"), 4294961979L));
        entity.setStrokeWidth(dbl(p.get("strokeWidth"), 2.5));
        entity.setBoundsJson(strNullable(p.get("boundsJson")));
        entity.setPointsJson(strNullable(p.get("pointsJson")));
        entity.setContent(strNullable(p.get("content")));
        entity.setAuthor(strNullable(p.get("author")));
        entity.setCreatedAt(lng(p.get("createdAt"), now));
        entity.setUpdatedAt(now);
        entity.setDeletedAt("DELETE".equalsIgnoreCase(item.operation()) ? Long.valueOf(now) : lngNullable(p.get("deletedAt")));
        entity.setVersion(existing == null ? 1L : existing.getVersion() + 1);
        annotationRepository.save(entity);
        return true;
    }

    private boolean applyNote(String userId, SyncDtos.SyncChangeItem item, long now, List<SyncDtos.SyncConflict> conflicts) {
        Map<String, Object> p = item.payload() != null ? item.payload() : Map.of();
        String id = str(p.get("id"), item.id());
        DocumentNoteEntity existing = documentNoteRepository.findByIdAndUserId(id, userId).orElse(null);

        if (existing != null && item.baseVersion() > 0 && existing.getVersion() > item.baseVersion()
                && existing.getUpdatedAt() > item.clientUpdatedAt()) {
            conflicts.add(conflict("note", id, item.baseVersion(), existing.getVersion(), EntityMapper.toDocumentNoteDto(existing)));
            return false;
        }

        String docId = existing != null ? existing.getDocumentId() : str(p.get("documentId"), "");
        if ("DELETE".equalsIgnoreCase(item.operation()) && existing == null) {
            return true;
        }
        if (docId.isBlank() || documentRepository.findByIdAndUserId(docId, userId).isEmpty()) {
            return true;
        }

        DocumentNoteEntity entity = existing != null ? existing : new DocumentNoteEntity();
        entity.setId(id);
        entity.setUserId(userId);
        entity.setDocumentId(docId);
        entity.setPageNumber((int) Math.max(1L, lng(p.get("pageNumber"), 1L)));
        entity.setTitle(str(p.get("title"), "Note"));
        entity.setContent(str(p.get("content"), ""));
        entity.setCreatedAt(lng(p.get("createdAt"), now));
        entity.setUpdatedAt(now);
        entity.setDeletedAt("DELETE".equalsIgnoreCase(item.operation()) ? Long.valueOf(now) : lngNullable(p.get("deletedAt")));
        entity.setVersion(existing == null ? 1L : existing.getVersion() + 1);
        documentNoteRepository.save(entity);
        return true;
    }

    private boolean applyReadingGoal(String userId, SyncDtos.SyncChangeItem item, long now, List<SyncDtos.SyncConflict> conflicts) {
        Map<String, Object> p = item.payload() != null ? item.payload() : Map.of();
        ReadingGoalEntity existing = readingGoalRepository.findByUserId(userId).orElse(null);
        if (existing != null && item.baseVersion() > 0 && existing.getVersion() > item.baseVersion()
                && existing.getUpdatedAt() > item.clientUpdatedAt()) {
            conflicts.add(conflict("reading_goal", existing.getId(), item.baseVersion(), existing.getVersion(), EntityMapper.toReadingGoalDto(existing)));
            return false;
        }
        ReadingGoalEntity entity = existing != null ? existing : new ReadingGoalEntity();
        if (entity.getId() == null) {
            entity.setId(str(p.get("id"), UUID.randomUUID().toString()));
            entity.setUserId(userId);
            entity.setVersion(0L);
        }
        entity.setDailyPagesTarget((int) Math.max(1L, lng(p.get("dailyPagesTarget"), 20L)));
        entity.setDailyMinutesTarget((int) Math.max(1L, lng(p.get("dailyMinutesTarget"), 30L)));
        entity.setWeeklyDocsTarget((int) Math.max(1L, lng(p.get("weeklyDocsTarget"), 3L)));
        entity.setReminderEnabled(bool(p.get("reminderEnabled")));
        entity.setReminderHour((int) Math.max(0L, Math.min(23L, lng(p.get("reminderHour"), 20L))));
        entity.setReminderMinute((int) Math.max(0L, Math.min(59L, lng(p.get("reminderMinute"), 0L))));
        entity.setUpdatedAt(now);
        entity.setVersion(entity.getVersion() + 1);
        readingGoalRepository.save(entity);
        return true;
    }

    private boolean applyReadingSession(String userId, SyncDtos.SyncChangeItem item, long now) {
        Map<String, Object> p = item.payload() != null ? item.payload() : Map.of();
        String date = str(p.get("activityDate"), "");
        if (date.isBlank()) return true;
        String docId = strNullable(p.get("documentId"));
        ReadingSessionEntity entity = readingSessionRepository
                .findByUserIdAndActivityDateAndDocumentId(userId, date, docId)
                .orElseGet(() -> {
                    ReadingSessionEntity s = new ReadingSessionEntity();
                    s.setId(str(p.get("id"), item.id()));
                    s.setUserId(userId);
                    s.setDocumentId(docId);
                    s.setActivityDate(date);
                    return s;
                });
        entity.setPagesRead(Math.max(entity.getPagesRead(), (int) Math.max(0L, lng(p.get("pagesRead"), 0L))));
        entity.setSecondsSpent(Math.max(entity.getSecondsSpent(), (int) Math.max(0L, lng(p.get("secondsSpent"), 0L))));
        entity.setUpdatedAt(now);
        readingSessionRepository.save(entity);
        return true;
    }

    @SuppressWarnings("unchecked")
    private SyncDtos.SyncConflict conflict(String type, String id, long clientVersion, long serverVersion, Object dto) {
        Map<String, Object> map = objectMapper.convertValue(dto, Map.class);
        return new SyncDtos.SyncConflict(type, id, clientVersion, serverVersion, "SERVER_WINS_NEWER", map);
    }

    private String str(Object v, String fallback) {
        return v == null ? fallback : String.valueOf(v);
    }

    private String strNullable(Object v) {
        return v == null ? null : String.valueOf(v);
    }

    private long lng(Object v, long fallback) {
        if (v instanceof Number n) return n.longValue();
        if (v instanceof String s) {
            try { return Long.parseLong(s); } catch (NumberFormatException ignored) {}
        }
        return fallback;
    }

    private Long lngNullable(Object v) {
        if (v == null) return null;
        if (v instanceof Number n) return n.longValue();
        if (v instanceof String s) {
            try { return Long.parseLong(s); } catch (NumberFormatException ignored) {}
        }
        return null;
    }

    private double dbl(Object v, double fallback) {
        if (v instanceof Number n) return n.doubleValue();
        if (v instanceof String s) {
            try { return Double.parseDouble(s); } catch (NumberFormatException ignored) {}
        }
        return fallback;
    }

    private boolean bool(Object v) {
        if (v instanceof Boolean b) return b;
        if (v instanceof Number n) return n.intValue() != 0;
        if (v instanceof String s) return Boolean.parseBoolean(s);
        return false;
    }
}
