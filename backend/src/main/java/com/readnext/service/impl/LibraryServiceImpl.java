package com.readnext.service.impl;

import com.readnext.dto.LibraryDtos;
import com.readnext.dto.PagedResponse;
import com.readnext.entity.*;
import com.readnext.exception.ApiException;
import com.readnext.mapper.EntityMapper;
import com.readnext.repository.*;
import com.readnext.service.LibraryService;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.PageRequest;
import org.springframework.data.domain.Sort;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.time.Instant;
import java.util.List;
import java.util.Set;
import java.util.UUID;

@Service
public class LibraryServiceImpl implements LibraryService {
    private final DocumentRepository documentRepository;
    private final FolderRepository folderRepository;
    private final TagRepository tagRepository;
    private final DocumentTagRepository documentTagRepository;
    private final BookmarkRepository bookmarkRepository;
    private final AnnotationRepository annotationRepository;
    private final OperationHistoryRepository operationHistoryRepository;

    public LibraryServiceImpl(
            DocumentRepository documentRepository,
            FolderRepository folderRepository,
            TagRepository tagRepository,
            DocumentTagRepository documentTagRepository,
            BookmarkRepository bookmarkRepository,
            AnnotationRepository annotationRepository,
            OperationHistoryRepository operationHistoryRepository
    ) {
        this.documentRepository = documentRepository;
        this.folderRepository = folderRepository;
        this.tagRepository = tagRepository;
        this.documentTagRepository = documentTagRepository;
        this.bookmarkRepository = bookmarkRepository;
        this.annotationRepository = annotationRepository;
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
    public List<LibraryDtos.DocumentDto> listTrash(String userId) {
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
        documentRepository.delete(entity);
    }

    @Override
    @Transactional
    public void emptyTrash(String userId) {
        List<DocumentEntity> trashed = documentRepository.findAllByUserIdAndDeletedAtIsNotNullOrderByDeletedAtDesc(userId);
        for (DocumentEntity doc : trashed) {
            documentTagRepository.deleteAllByIdDocumentId(doc.getId());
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

    private List<String> tagIdsFor(String documentId) {
        return documentTagRepository.findAllByIdDocumentId(documentId).stream()
                .map(link -> link.getId().getTagId())
                .toList();
    }
}
