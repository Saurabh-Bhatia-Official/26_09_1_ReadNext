package com.readnext.service;

import com.readnext.dto.LibraryDtos;
import com.readnext.dto.PagedResponse;

import java.util.List;

public interface LibraryService {
    PagedResponse<LibraryDtos.DocumentDto> listDocuments(String userId, String folderId, String query, int page, int size);
    List<LibraryDtos.DocumentDto> listFavorites(String userId);
    List<LibraryDtos.DocumentDto> listRecent(String userId);
    List<LibraryDtos.DocumentDto> listTrash(String userId);
    LibraryDtos.DocumentDto saveDocument(String userId, LibraryDtos.DocumentDto dto);
    LibraryDtos.DocumentDto restoreDocument(String userId, String docId);
    void softDeleteDocument(String userId, String docId);
    void permanentDeleteDocument(String userId, String docId);
    void emptyTrash(String userId);

    List<LibraryDtos.FolderDto> listFolders(String userId);
    LibraryDtos.FolderDto saveFolder(String userId, LibraryDtos.FolderDto dto);
    void deleteFolder(String userId, String folderId);

    List<LibraryDtos.TagDto> listTags(String userId);
    LibraryDtos.TagDto saveTag(String userId, LibraryDtos.TagDto dto);
    void deleteTag(String userId, String tagId);
    void assignTags(String userId, String documentId, List<String> tagIds);

    List<LibraryDtos.BookmarkDto> listBookmarks(String userId, String documentId);
    LibraryDtos.BookmarkDto saveBookmark(String userId, LibraryDtos.BookmarkDto dto);
    void deleteBookmark(String userId, String bookmarkId);

    List<LibraryDtos.AnnotationDto> listAnnotations(String userId, String documentId);
    LibraryDtos.AnnotationDto saveAnnotation(String userId, LibraryDtos.AnnotationDto dto);
    void deleteAnnotation(String userId, String annotationId);

    PagedResponse<LibraryDtos.OperationHistoryDto> listOperationHistory(String userId, int page, int size);
    LibraryDtos.OperationHistoryDto recordOperation(String userId, LibraryDtos.OperationHistoryDto dto);

    LibraryDtos.DocumentDto duplicateDocument(String userId, String docId);
    void clearReadingHistory(String userId);
    int purgeExpiredTrashForUser(String userId);
    int purgeAllExpiredTrash();

    void uploadDocumentFile(String userId, String docId, String fileName, String checksum, byte[] bytes);
    byte[] downloadDocumentFile(String userId, String docId);

    List<LibraryDtos.DocumentNoteDto> listNotes(String userId, String documentId);
    LibraryDtos.DocumentNoteDto saveNote(String userId, LibraryDtos.DocumentNoteDto dto);
    void deleteNote(String userId, String noteId);

    LibraryDtos.ReadingGoalDto getReadingGoal(String userId);
    LibraryDtos.ReadingGoalDto saveReadingGoal(String userId, LibraryDtos.ReadingGoalDto dto);
    List<LibraryDtos.ReadingSessionDto> listReadingSessions(String userId);
    LibraryDtos.ReadingSessionDto recordReadingSession(String userId, LibraryDtos.ReadingSessionDto dto);
}
