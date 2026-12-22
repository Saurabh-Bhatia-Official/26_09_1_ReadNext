package com.readnext.service.impl;

import com.readnext.dto.LibraryDtos;
import com.readnext.dto.PagedResponse;
import com.readnext.entity.*;
import com.readnext.exception.ApiException;
import com.readnext.mapper.EntityMapper;
import com.readnext.repository.*;
import com.readnext.service.LibraryService;
import org.apache.pdfbox.Loader;
import org.apache.pdfbox.pdmodel.PDDocument;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.PageRequest;
import org.springframework.data.domain.Sort;
import org.springframework.scheduling.annotation.Scheduled;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.io.IOException;
import java.security.MessageDigest;
import java.time.Instant;
import java.time.temporal.ChronoUnit;
import java.util.HexFormat;
import java.util.List;
import java.util.Set;
import java.util.UUID;

@Service
public class LibraryServiceImpl implements LibraryService {
    private static final long TRASH_RETENTION_DAYS = 30L;

    private final DocumentRepository documentRepository;
    private final DocumentFileRepository documentFileRepository;
    private final FolderRepository folderRepository;
    private final TagRepository tagRepository;
    private final DocumentTagRepository documentTagRepository;
    private final BookmarkRepository bookmarkRepository;
    private final AnnotationRepository annotationRepository;
    private final DocumentNoteRepository documentNoteRepository;
    private final ReadingGoalRepository readingGoalRepository;
    private final ReadingSessionRepository readingSessionRepository;
    private final OperationHistoryRepository operationHistoryRepository;

    public LibraryServiceImpl(
            DocumentRepository documentRepository,
            DocumentFileRepository documentFileRepository,
            FolderRepository folderRepository,
            TagRepository tagRepository,
            DocumentTagRepository documentTagRepository,
            BookmarkRepository bookmarkRepository,
            AnnotationRepository annotationRepository,
            DocumentNoteRepository documentNoteRepository,
            ReadingGoalRepository readingGoalRepository,
            ReadingSessionRepository readingSessionRepository,
            OperationHistoryRepository operationHistoryRepository
    ) {
        this.documentRepository = documentRepository;
        this.documentFileRepository = documentFileRepository;
        this.folderRepository = folderRepository;
        this.tagRepository = tagRepository;
        this.documentTagRepository = documentTagRepository;
        this.bookmarkRepository = bookmarkRepository;
        this.annotationRepository = annotationRepository;
        this.documentNoteRepository = documentNoteRepository;
        this.readingGoalRepository = readingGoalRepository;
        this.readingSessionRepository = readingSessionRepository;
        this.operationHistoryRepository = operationHistoryRepository;
    }

    @Override
    public PagedResponse<LibraryDtos.DocumentDto> listDocuments(String userId, String folderId, String query, int page, int size) {
        if (query != null && !query.isBlank()) {
            List<LibraryDtos.DocumentDto> matches = documentRepository.searchByQuery(userId, query.trim()).stream()
                    .map(d -> EntityMapper.toDocumentDto(d, tagIdsFor(d.getId())))
                    .toList();
            return new PagedResponse<>(matches, 0, matches.size(), matches.size(), 1);
        }
        PageRequest pageable = PageRequest.of(Math.max(page, 0), Math.min(Math.max(size, 1), 100), Sort.by(Sort.Direction.DESC, "updatedAt"));
        Page<DocumentEntity> paged = (folderId != null && !folderId.isBlank())
                ? documentRepository.findAllByUserIdAndFolderIdAndDeletedAtIsNull(userId, folderId, pageable)
                : documentRepository.findAllByUserIdAndDeletedAtIsNull(userId, pageable);
        List<LibraryDtos.DocumentDto> items = paged.getContent().stream()
                .map(d -> EntityMapper.toDocumentDto(d, tagIdsFor(d.getId())))
                .toList();
        return new PagedResponse<>(items, paged.getNumber(), paged.getSize(), paged.getTotalElements(), paged.getTotalPages());
    }

    @Override
    public List<LibraryDtos.DocumentDto> listFavorites(String userId) {
        return documentRepository.findAllByUserIdAndFavoriteTrueAndDeletedAtIsNull(userId).stream()
                .map(d -> EntityMapper.toDocumentDto(d, tagIdsFor(d.getId())))
                .toList();
    }

    @Override
    public List<LibraryDtos.DocumentDto> listRecent(String userId) {
        return documentRepository.findAllByUserIdAndLastOpenedAtIsNotNullAndDeletedAtIsNullOrderByLastOpenedAtDesc(userId)
                .stream()
                .map(d -> EntityMapper.toDocumentDto(d, tagIdsFor(d.getId())))
                .toList();
    }

    @Override
    @Transactional
    public List<LibraryDtos.DocumentDto> listTrash(String userId) {
        purgeExpiredTrashForUser(userId);
        return documentRepository.findAllByUserIdAndDeletedAtIsNotNullOrderByDeletedAtDesc(userId).stream()
                .map(d -> EntityMapper.toDocumentDto(d, tagIdsFor(d.getId())))
                .toList();
    }

    @Override
    @Transactional
    public LibraryDtos.DocumentDto saveDocument(String userId, LibraryDtos.DocumentDto dto) {
        long now = Instant.now().toEpochMilli();
        String id = (dto.id() != null && !dto.id().isBlank()) ? dto.id() : UUID.randomUUID().toString();
        DocumentEntity entity = documentRepository.findByIdAndUserId(id, userId).orElseGet(DocumentEntity::new);
        boolean isNew = entity.getId() == null;
        entity.setId(id);
        entity.setUserId(userId);
        entity.setFolderId(dto.folderId());
        entity.setTitle(dto.title().trim());
        entity.setFileName(dto.fileName().trim());
        entity.setStorageKey(dto.storageKey() != null && !dto.storageKey().isBlank() ? dto.storageKey() : id + ".pdf");
        entity.setFileSize(dto.fileSize());
        entity.setPageCount(Math.max(1, dto.pageCount()));
        entity.setChecksum(dto.checksum());
        entity.setFavorite(dto.favorite());
        entity.setPinned(dto.pinned());
        entity.setLastPage(Math.max(1, dto.lastPage()));
        entity.setReadingProgress(dto.readingProgress());
        entity.setLastOpenedAt(dto.lastOpenedAt());
        entity.setEncrypted(dto.encrypted());
        entity.setHasPassword(dto.hasPassword());
        entity.setPasswordHint(dto.passwordHint());
        entity.setPermissionsJson(dto.permissionsJson());
        entity.setCloudBackedUp(dto.cloudBackedUp());
        entity.setCloudObjectKey(dto.cloudObjectKey());
        if (isNew) {
            entity.setCreatedAt(dto.createdAt() > 0 ? dto.createdAt() : now);
            entity.setVersion(1L);
        } else {
            entity.setVersion(entity.getVersion() + 1);
        }
        entity.setUpdatedAt(now);
        entity.setDeletedAt(dto.deletedAt());
        documentRepository.save(entity);

        if (dto.tagIds() != null) {
            assignTags(userId, id, dto.tagIds());
        }
        return EntityMapper.toDocumentDto(entity, tagIdsFor(id));
    }

    @Override
    @Transactional
    public LibraryDtos.DocumentDto restoreDocument(String userId, String docId) {
        DocumentEntity entity = documentRepository.findByIdAndUserId(docId, userId)
                .orElseThrow(() -> ApiException.notFound("Document not found"));
        entity.setDeletedAt(null);
        entity.setUpdatedAt(Instant.now().toEpochMilli());
        entity.setVersion(entity.getVersion() + 1);
        documentRepository.save(entity);
        return EntityMapper.toDocumentDto(entity, tagIdsFor(docId));
    }

    @Override
    @Transactional
    public void softDeleteDocument(String userId, String docId) {
        DocumentEntity entity = documentRepository.findByIdAndUserId(docId, userId)
                .orElseThrow(() -> ApiException.notFound("Document not found"));
        long now = Instant.now().toEpochMilli();
        entity.setDeletedAt(now);
        entity.setUpdatedAt(now);
        entity.setVersion(entity.getVersion() + 1);
        documentRepository.save(entity);
    }

    @Override
    @Transactional
    public void permanentDeleteDocument(String userId, String docId) {
        DocumentEntity entity = documentRepository.findByIdAndUserId(docId, userId)
                .orElseThrow(() -> ApiException.notFound("Document not found"));
        documentTagRepository.deleteAllByIdDocumentId(docId);
        documentFileRepository.deleteByUserIdAndDocumentId(userId, docId);
        documentRepository.delete(entity);
    }

    @Override
    @Transactional
    public void emptyTrash(String userId) {
        List<DocumentEntity> trashed = documentRepository.findAllByUserIdAndDeletedAtIsNotNullOrderByDeletedAtDesc(userId);
        for (DocumentEntity doc : trashed) {
            documentTagRepository.deleteAllByIdDocumentId(doc.getId());
            documentFileRepository.deleteByUserIdAndDocumentId(userId, doc.getId());
        }
        documentRepository.deleteAll(trashed);
    }

    @Override
    public List<LibraryDtos.FolderDto> listFolders(String userId) {
        return folderRepository.findAllByUserIdAndDeletedAtIsNullOrderByNameAsc(userId).stream()
                .map(EntityMapper::toFolderDto)
                .toList();
    }

    @Override
    @Transactional
    public LibraryDtos.FolderDto saveFolder(String userId, LibraryDtos.FolderDto dto) {
        long now = Instant.now().toEpochMilli();
        String id = (dto.id() != null && !dto.id().isBlank()) ? dto.id() : UUID.randomUUID().toString();
        FolderEntity entity = folderRepository.findByIdAndUserId(id, userId).orElseGet(FolderEntity::new);
        boolean isNew = entity.getId() == null;
        entity.setId(id);
        entity.setUserId(userId);
        entity.setParentId(dto.parentId());
        entity.setName(dto.name().trim());
        entity.setColor(dto.color() != 0 ? dto.color() : 4280391411L);
        if (isNew) {
            entity.setCreatedAt(dto.createdAt() > 0 ? dto.createdAt() : now);
            entity.setVersion(1L);
        } else {
            entity.setVersion(entity.getVersion() + 1);
        }
        entity.setUpdatedAt(now);
        entity.setDeletedAt(dto.deletedAt());
        folderRepository.save(entity);
        return EntityMapper.toFolderDto(entity);
    }

    @Override
    @Transactional
    public void deleteFolder(String userId, String folderId) {
        FolderEntity entity = folderRepository.findByIdAndUserId(folderId, userId)
                .orElseThrow(() -> ApiException.notFound("Folder not found"));
        long now = Instant.now().toEpochMilli();
        List<DocumentEntity> linkedDocs = documentRepository.findAllByUserIdAndFolderId(userId, folderId);
        for (DocumentEntity doc : linkedDocs) {
            doc.setFolderId(null);
            doc.setUpdatedAt(now);
            doc.setVersion(doc.getVersion() + 1);
        }
        if (!linkedDocs.isEmpty()) {
            documentRepository.saveAll(linkedDocs);
        }
        entity.setDeletedAt(now);
        entity.setUpdatedAt(now);
        entity.setVersion(entity.getVersion() + 1);
        folderRepository.save(entity);
    }

    @Override
    public List<LibraryDtos.TagDto> listTags(String userId) {
        return tagRepository.findAllByUserIdAndDeletedAtIsNullOrderByNameAsc(userId).stream()
                .map(EntityMapper::toTagDto)
                .toList();
    }

    @Override
    @Transactional
    public LibraryDtos.TagDto saveTag(String userId, LibraryDtos.TagDto dto) {
        long now = Instant.now().toEpochMilli();
        String id = (dto.id() != null && !dto.id().isBlank()) ? dto.id() : UUID.randomUUID().toString();
        TagEntity entity = tagRepository.findByIdAndUserId(id, userId).orElseGet(TagEntity::new);
        boolean isNew = entity.getId() == null;
        entity.setId(id);
        entity.setUserId(userId);
        entity.setName(dto.name().trim());
        entity.setCategory(dto.category() != null && !dto.category().isBlank() ? dto.category().trim() : "General");
        entity.setColor(dto.color() != 0 ? dto.color() : 4280391411L);
        if (isNew) {
            entity.setCreatedAt(dto.createdAt() > 0 ? dto.createdAt() : now);
            entity.setVersion(1L);
        } else {
            entity.setVersion(entity.getVersion() + 1);
        }
        entity.setUpdatedAt(now);
        entity.setDeletedAt(dto.deletedAt());
        tagRepository.save(entity);
        return EntityMapper.toTagDto(entity);
    }

    @Override
    @Transactional
    public void deleteTag(String userId, String tagId) {
        TagEntity entity = tagRepository.findByIdAndUserId(tagId, userId)
                .orElseThrow(() -> ApiException.notFound("Tag not found"));
        long now = Instant.now().toEpochMilli();
        entity.setDeletedAt(now);
        entity.setUpdatedAt(now);
        entity.setVersion(entity.getVersion() + 1);
        tagRepository.save(entity);
    }

    @Override
    @Transactional
    public void assignTags(String userId, String documentId, List<String> tagIds) {
        documentRepository.findByIdAndUserId(documentId, userId)
                .orElseThrow(() -> ApiException.notFound("Document not found"));
        documentTagRepository.deleteAllByIdDocumentId(documentId);
        documentTagRepository.flush();
        long now = Instant.now().toEpochMilli();
        Set<String> seen = new java.util.LinkedHashSet<>();
        for (String tagId : tagIds) {
            if (tagId == null || !seen.add(tagId)) continue;
            if (!tagRepository.existsById(tagId)) continue;
            DocumentTagEntity link = new DocumentTagEntity();
            link.setId(new DocumentTagEntity.DocumentTagId(documentId, tagId));
            link.setCreatedAt(now);
            documentTagRepository.save(link);
        }
    }

    @Override
    public List<LibraryDtos.BookmarkDto> listBookmarks(String userId, String documentId) {
        return bookmarkRepository.findAllByUserIdAndDocumentIdAndDeletedAtIsNullOrderByPageNumberAsc(userId, documentId)
                .stream()
                .map(EntityMapper::toBookmarkDto)
                .toList();
    }

    @Override
    @Transactional
    public LibraryDtos.BookmarkDto saveBookmark(String userId, LibraryDtos.BookmarkDto dto) {
        long now = Instant.now().toEpochMilli();
        String id = (dto.id() != null && !dto.id().isBlank()) ? dto.id() : UUID.randomUUID().toString();
        BookmarkEntity entity = bookmarkRepository.findByIdAndUserId(id, userId).orElseGet(BookmarkEntity::new);
        boolean isNew = entity.getId() == null;
        entity.setId(id);
        entity.setUserId(userId);
        entity.setDocumentId(dto.documentId());
        entity.setPageNumber(Math.max(1, dto.pageNumber()));
        entity.setTitle(dto.title().trim());
        entity.setNote(dto.note());
        if (isNew) {
            entity.setCreatedAt(dto.createdAt() > 0 ? dto.createdAt() : now);
            entity.setVersion(1L);
        } else {
            entity.setVersion(entity.getVersion() + 1);
        }
        entity.setUpdatedAt(now);
        entity.setDeletedAt(dto.deletedAt());
        bookmarkRepository.save(entity);
        return EntityMapper.toBookmarkDto(entity);
    }

    @Override
    @Transactional
    public void deleteBookmark(String userId, String bookmarkId) {
        BookmarkEntity entity = bookmarkRepository.findByIdAndUserId(bookmarkId, userId)
                .orElseThrow(() -> ApiException.notFound("Bookmark not found"));
        long now = Instant.now().toEpochMilli();
        entity.setDeletedAt(now);
        entity.setUpdatedAt(now);
        entity.setVersion(entity.getVersion() + 1);
        bookmarkRepository.save(entity);
    }

    @Override
    public List<LibraryDtos.AnnotationDto> listAnnotations(String userId, String documentId) {
        return annotationRepository
                .findAllByUserIdAndDocumentIdAndDeletedAtIsNullOrderByPageNumberAscCreatedAtAsc(userId, documentId)
                .stream()
                .map(EntityMapper::toAnnotationDto)
                .toList();
    }

    @Override
    @Transactional
    public LibraryDtos.AnnotationDto saveAnnotation(String userId, LibraryDtos.AnnotationDto dto) {
        long now = Instant.now().toEpochMilli();
        String id = (dto.id() != null && !dto.id().isBlank()) ? dto.id() : UUID.randomUUID().toString();
        AnnotationEntity entity = annotationRepository.findByIdAndUserId(id, userId).orElseGet(AnnotationEntity::new);
        boolean isNew = entity.getId() == null;
        entity.setId(id);
        entity.setUserId(userId);
        entity.setDocumentId(dto.documentId());
        entity.setPageNumber(Math.max(0, dto.pageNumber()));
        entity.setType(dto.type().trim().toLowerCase());
        entity.setColor(dto.color());
        entity.setStrokeWidth(dto.strokeWidth() > 0 ? dto.strokeWidth() : 2.5);
        entity.setBoundsJson(dto.boundsJson());
        entity.setPointsJson(dto.pointsJson());
        entity.setContent(dto.content());
        entity.setAuthor(dto.author());
        if (isNew) {
            entity.setCreatedAt(dto.createdAt() > 0 ? dto.createdAt() : now);
            entity.setVersion(1L);
        } else {
            entity.setVersion(entity.getVersion() + 1);
        }
        entity.setUpdatedAt(now);
        entity.setDeletedAt(dto.deletedAt());
        annotationRepository.save(entity);
        return EntityMapper.toAnnotationDto(entity);
    }

    @Override
    @Transactional
    public void deleteAnnotation(String userId, String annotationId) {
        AnnotationEntity entity = annotationRepository.findByIdAndUserId(annotationId, userId)
                .orElseThrow(() -> ApiException.notFound("Annotation not found"));
        long now = Instant.now().toEpochMilli();
        entity.setDeletedAt(now);
        entity.setUpdatedAt(now);
        entity.setVersion(entity.getVersion() + 1);
        annotationRepository.save(entity);
    }

    @Override
    public PagedResponse<LibraryDtos.OperationHistoryDto> listOperationHistory(String userId, int page, int size) {
        PageRequest pageable = PageRequest.of(Math.max(page, 0), Math.min(Math.max(size, 1), 100));
        Page<OperationHistoryEntity> paged = operationHistoryRepository.findAllByUserIdOrderByCreatedAtDesc(userId, pageable);
        List<LibraryDtos.OperationHistoryDto> items = paged.getContent().stream()
                .map(EntityMapper::toOperationDto)
                .toList();
        return new PagedResponse<>(items, paged.getNumber(), paged.getSize(), paged.getTotalElements(), paged.getTotalPages());
    }

    @Override
    @Transactional
    public LibraryDtos.OperationHistoryDto recordOperation(String userId, LibraryDtos.OperationHistoryDto dto) {
        long now = Instant.now().toEpochMilli();
        OperationHistoryEntity entity = new OperationHistoryEntity();
        entity.setId(dto.id() != null && !dto.id().isBlank() ? dto.id() : UUID.randomUUID().toString());
        entity.setUserId(userId);
        entity.setDocumentId(dto.documentId());
        entity.setOperationType(dto.operationType());
        entity.setInputSummary(dto.inputSummary());
        entity.setOutputPath(dto.outputPath());
        entity.setOutputSize(dto.outputSize());
        entity.setStatus(dto.status());
        entity.setDurationMs(dto.durationMs());
        entity.setDetailsJson(dto.detailsJson());
        entity.setCreatedAt(dto.createdAt() > 0 ? dto.createdAt() : now);
        operationHistoryRepository.save(entity);
        return EntityMapper.toOperationDto(entity);
    }

    @Override
    @Transactional
    public LibraryDtos.DocumentDto duplicateDocument(String userId, String docId) {
        DocumentEntity source = documentRepository.findByIdAndUserId(docId, userId)
                .orElseThrow(() -> ApiException.notFound("Document not found"));
        long now = Instant.now().toEpochMilli();
        String newId = UUID.randomUUID().toString();
        DocumentEntity copy = new DocumentEntity();
        copy.setId(newId);
        copy.setUserId(userId);
        copy.setFolderId(source.getFolderId());
        copy.setTitle(source.getTitle() + " (Copy)");
        String fileName = source.getFileName();
        String copyFileName = fileName.toLowerCase().endsWith(".pdf")
                ? fileName.substring(0, fileName.length() - 4) + "_copy.pdf"
                : fileName + "_copy.pdf";
        copy.setFileName(copyFileName);
        copy.setStorageKey(newId + ".pdf");
        copy.setFileSize(source.getFileSize());
        copy.setPageCount(source.getPageCount());
        copy.setChecksum(source.getChecksum());
        copy.setFavorite(false);
        copy.setPinned(false);
        copy.setLastPage(1);
        copy.setReadingProgress(0.0);
        copy.setEncrypted(source.isEncrypted());
        copy.setHasPassword(source.isHasPassword());
        copy.setPasswordHint(source.getPasswordHint());
        copy.setPermissionsJson(source.getPermissionsJson());
        copy.setCreatedAt(now);
        copy.setUpdatedAt(now);
        copy.setVersion(1L);
        documentRepository.save(copy);

        List<String> tagIds = tagIdsFor(docId);
        if (!tagIds.isEmpty()) {
            assignTags(userId, newId, tagIds);
        }

        documentFileRepository.findByUserIdAndDocumentId(userId, docId).ifPresent(srcFile -> {
            DocumentFileEntity fileCopy = new DocumentFileEntity();
            fileCopy.setId(UUID.randomUUID().toString());
            fileCopy.setUserId(userId);
            fileCopy.setDocumentId(newId);
            fileCopy.setFileName(copyFileName);
            fileCopy.setFileSize(srcFile.getFileSize());
            fileCopy.setChecksum(srcFile.getChecksum());
            fileCopy.setContentBytes(srcFile.getContentBytes());
            fileCopy.setCreatedAt(now);
            fileCopy.setUpdatedAt(now);
            documentFileRepository.save(fileCopy);
        });

        return EntityMapper.toDocumentDto(copy, tagIds);
    }

    @Override
    @Transactional
    public void clearReadingHistory(String userId) {
        long now = Instant.now().toEpochMilli();
        List<DocumentEntity> recent = documentRepository.findAllByUserIdAndLastOpenedAtIsNotNull(userId);
        for (DocumentEntity doc : recent) {
            doc.setLastOpenedAt(null);
            doc.setUpdatedAt(now);
            doc.setVersion(doc.getVersion() + 1);
        }
        if (!recent.isEmpty()) {
            documentRepository.saveAll(recent);
        }
    }

    @Override
    @Transactional
    public int purgeExpiredTrashForUser(String userId) {
        long cutoff = Instant.now().minus(TRASH_RETENTION_DAYS, ChronoUnit.DAYS).toEpochMilli();
        List<DocumentEntity> expired = documentRepository.findAllByUserIdAndDeletedAtIsNotNullAndDeletedAtBefore(userId, cutoff);
        if (expired.isEmpty()) return 0;
        for (DocumentEntity doc : expired) {
            documentTagRepository.deleteAllByIdDocumentId(doc.getId());
            documentFileRepository.deleteByUserIdAndDocumentId(userId, doc.getId());
        }
        documentRepository.deleteAll(expired);
        return expired.size();
    }

    @Override
    @Scheduled(cron = "0 0 3 * * *")
    @Transactional
    public int purgeAllExpiredTrash() {
        long cutoff = Instant.now().minus(TRASH_RETENTION_DAYS, ChronoUnit.DAYS).toEpochMilli();
        List<DocumentEntity> expired = documentRepository.findAllByDeletedAtIsNotNullAndDeletedAtBefore(cutoff);
        if (expired.isEmpty()) return 0;
        for (DocumentEntity doc : expired) {
            documentTagRepository.deleteAllByIdDocumentId(doc.getId());
            documentFileRepository.deleteByUserIdAndDocumentId(doc.getUserId(), doc.getId());
        }
        documentRepository.deleteAll(expired);
        return expired.size();
    }

    @Override
    @Transactional
    public void uploadDocumentFile(String userId, String docId, String fileName, String checksum, byte[] bytes) {
        DocumentEntity doc = documentRepository.findByIdAndUserId(docId, userId)
                .orElseThrow(() -> ApiException.notFound("Document not found"));
        if (bytes == null || bytes.length == 0) {
            throw ApiException.badRequest("INVALID_PDF", "Uploaded file is empty");
        }
        int pageCount = doc.getPageCount();
        try (PDDocument pdf = Loader.loadPDF(bytes)) {
            if (pdf.getNumberOfPages() < 1) {
                throw ApiException.badRequest("INVALID_PDF", "PDF contains no pages");
            }
            pageCount = pdf.getNumberOfPages();
        } catch (ApiException ex) {
            throw ex;
        } catch (IOException ex) {
            // Allow encrypted PDFs that start with %PDF- when metadata marks encrypted
            String header = bytes.length >= 5 ? new String(bytes, 0, 5) : "";
            if (!"%PDF-".equals(header)) {
                throw ApiException.badRequest("INVALID_PDF", "File is not a valid PDF");
            }
        }
        long now = Instant.now().toEpochMilli();
        String computedChecksum = (checksum != null && !checksum.isBlank()) ? checksum : sha256Hex(bytes);

        DocumentFileEntity entity = documentFileRepository.findByUserIdAndDocumentId(userId, docId)
                .orElseGet(DocumentFileEntity::new);
        if (entity.getId() == null) {
            entity.setId(UUID.randomUUID().toString());
            entity.setCreatedAt(now);
        }
        entity.setUserId(userId);
        entity.setDocumentId(docId);
        entity.setFileName((fileName != null && !fileName.isBlank()) ? fileName : doc.getFileName());
        entity.setFileSize(bytes.length);
        entity.setChecksum(computedChecksum);
        entity.setContentBytes(bytes);
        entity.setUpdatedAt(now);
        documentFileRepository.save(entity);

        doc.setFileSize(bytes.length);
        doc.setPageCount(Math.max(1, pageCount));
        doc.setChecksum(computedChecksum);
        doc.setUpdatedAt(now);
        doc.setVersion(doc.getVersion() + 1);
        documentRepository.save(doc);
    }

    @Override
    public byte[] downloadDocumentFile(String userId, String docId) {
        documentRepository.findByIdAndUserId(docId, userId)
                .orElseThrow(() -> ApiException.notFound("Document not found"));
        DocumentFileEntity file = documentFileRepository.findByUserIdAndDocumentId(userId, docId)
                .orElseThrow(() -> ApiException.notFound("PDF binary file not uploaded for this document"));
        return file.getContentBytes();
    }

    @Override
    public List<LibraryDtos.DocumentNoteDto> listNotes(String userId, String documentId) {
        return documentNoteRepository
                .findAllByUserIdAndDocumentIdAndDeletedAtIsNullOrderByUpdatedAtDesc(userId, documentId)
                .stream()
                .map(EntityMapper::toDocumentNoteDto)
                .toList();
    }

    @Override
    @Transactional
    public LibraryDtos.DocumentNoteDto saveNote(String userId, LibraryDtos.DocumentNoteDto dto) {
        documentRepository.findByIdAndUserId(dto.documentId(), userId)
                .orElseThrow(() -> ApiException.notFound("Document not found"));
        long now = Instant.now().toEpochMilli();
        String id = (dto.id() != null && !dto.id().isBlank()) ? dto.id() : UUID.randomUUID().toString();
        DocumentNoteEntity entity = documentNoteRepository.findByIdAndUserId(id, userId)
                .orElseGet(DocumentNoteEntity::new);
        boolean isNew = entity.getId() == null;
        entity.setId(id);
        entity.setUserId(userId);
        entity.setDocumentId(dto.documentId());
        entity.setPageNumber(Math.max(1, dto.pageNumber()));
        entity.setTitle(dto.title().trim());
        entity.setContent(dto.content());
        if (isNew) {
            entity.setCreatedAt(dto.createdAt() > 0 ? dto.createdAt() : now);
            entity.setVersion(1L);
        } else {
            entity.setVersion(entity.getVersion() + 1);
        }
        entity.setUpdatedAt(now);
        entity.setDeletedAt(dto.deletedAt());
        documentNoteRepository.save(entity);
        return EntityMapper.toDocumentNoteDto(entity);
    }

    @Override
    @Transactional
    public void deleteNote(String userId, String noteId) {
        DocumentNoteEntity entity = documentNoteRepository.findByIdAndUserId(noteId, userId)
                .orElseThrow(() -> ApiException.notFound("Note not found"));
        long now = Instant.now().toEpochMilli();
        entity.setDeletedAt(now);
        entity.setUpdatedAt(now);
        entity.setVersion(entity.getVersion() + 1);
        documentNoteRepository.save(entity);
    }

    @Override
    @Transactional
    public LibraryDtos.ReadingGoalDto getReadingGoal(String userId) {
        ReadingGoalEntity entity = readingGoalRepository.findByUserId(userId).orElseGet(() -> {
            ReadingGoalEntity g = new ReadingGoalEntity();
            g.setId(UUID.randomUUID().toString());
            g.setUserId(userId);
            g.setUpdatedAt(Instant.now().toEpochMilli());
            return readingGoalRepository.save(g);
        });
        return EntityMapper.toReadingGoalDto(entity);
    }

    @Override
    @Transactional
    public LibraryDtos.ReadingGoalDto saveReadingGoal(String userId, LibraryDtos.ReadingGoalDto dto) {
        long now = Instant.now().toEpochMilli();
        ReadingGoalEntity entity = readingGoalRepository.findByUserId(userId).orElseGet(() -> {
            ReadingGoalEntity g = new ReadingGoalEntity();
            g.setId(dto.id() != null && !dto.id().isBlank() ? dto.id() : UUID.randomUUID().toString());
            g.setUserId(userId);
            g.setVersion(0L);
            return g;
        });
        entity.setDailyPagesTarget(Math.max(1, dto.dailyPagesTarget()));
        entity.setDailyMinutesTarget(Math.max(1, dto.dailyMinutesTarget()));
        entity.setWeeklyDocsTarget(Math.max(1, dto.weeklyDocsTarget()));
        entity.setReminderEnabled(dto.reminderEnabled());
        entity.setReminderHour(Math.max(0, Math.min(23, dto.reminderHour())));
        entity.setReminderMinute(Math.max(0, Math.min(59, dto.reminderMinute())));
        entity.setUpdatedAt(now);
        entity.setVersion(entity.getVersion() + 1);
        readingGoalRepository.save(entity);
        return EntityMapper.toReadingGoalDto(entity);
    }

    @Override
    public List<LibraryDtos.ReadingSessionDto> listReadingSessions(String userId) {
        return readingSessionRepository.findAllByUserIdOrderByActivityDateDesc(userId).stream()
                .map(EntityMapper::toReadingSessionDto)
                .toList();
    }

    @Override
    @Transactional
    public LibraryDtos.ReadingSessionDto recordReadingSession(String userId, LibraryDtos.ReadingSessionDto dto) {
        long now = Instant.now().toEpochMilli();
        String date = dto.activityDate().trim();
        ReadingSessionEntity entity = readingSessionRepository
                .findByUserIdAndActivityDateAndDocumentId(userId, date, dto.documentId())
                .orElseGet(() -> {
                    ReadingSessionEntity s = new ReadingSessionEntity();
                    s.setId(dto.id() != null && !dto.id().isBlank() ? dto.id() : UUID.randomUUID().toString());
                    s.setUserId(userId);
                    s.setDocumentId(dto.documentId());
                    s.setActivityDate(date);
                    return s;
                });
        entity.setPagesRead(Math.max(entity.getPagesRead(), Math.max(0, dto.pagesRead())));
        entity.setSecondsSpent(Math.max(entity.getSecondsSpent(), Math.max(0, dto.secondsSpent())));
        entity.setUpdatedAt(now);
        readingSessionRepository.save(entity);
        return EntityMapper.toReadingSessionDto(entity);
    }

    private String sha256Hex(byte[] bytes) {
        try {
            byte[] digest = MessageDigest.getInstance("SHA-256").digest(bytes);
            return HexFormat.of().formatHex(digest);
        } catch (Exception e) {
            return null;
        }
    }

    private List<String> tagIdsFor(String documentId) {
        return documentTagRepository.findAllByIdDocumentId(documentId).stream()
                .map(link -> link.getId().getTagId())
                .toList();
    }
}
