package com.readnext.controller;

import com.readnext.dto.ApiResponse;
import com.readnext.dto.LibraryDtos;
import com.readnext.dto.PagedResponse;
import com.readnext.security.UserPrincipal;
import com.readnext.service.LibraryService;
import jakarta.validation.Valid;
import org.springframework.http.HttpHeaders;
import org.springframework.http.MediaType;
import org.springframework.http.ResponseEntity;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.web.bind.annotation.*;
import org.springframework.web.multipart.MultipartFile;

import java.io.IOException;
import java.util.List;
import java.util.Map;

@RestController
@RequestMapping("/api/v1")
public class LibraryController {
    private final LibraryService libraryService;

    public LibraryController(LibraryService libraryService) {
        this.libraryService = libraryService;
    }

    @GetMapping("/documents")
    public ApiResponse<PagedResponse<LibraryDtos.DocumentDto>> listDocuments(
            @AuthenticationPrincipal UserPrincipal principal,
            @RequestParam(required = false) String folderId,
            @RequestParam(required = false) String q,
            @RequestParam(defaultValue = "0") int page,
            @RequestParam(defaultValue = "50") int size
    ) {
        return ApiResponse.ok(libraryService.listDocuments(principal.userId(), folderId, q, page, size));
    }

    @PostMapping("/documents")
    public ApiResponse<LibraryDtos.DocumentDto> saveDocument(
            @AuthenticationPrincipal UserPrincipal principal,
            @Valid @RequestBody LibraryDtos.DocumentDto dto
    ) {
        return ApiResponse.ok("Document saved", libraryService.saveDocument(principal.userId(), dto));
    }

    @GetMapping("/favorites")
    public ApiResponse<List<LibraryDtos.DocumentDto>> listFavorites(@AuthenticationPrincipal UserPrincipal principal) {
        return ApiResponse.ok(libraryService.listFavorites(principal.userId()));
    }

    @GetMapping("/recent")
    public ApiResponse<List<LibraryDtos.DocumentDto>> listRecent(@AuthenticationPrincipal UserPrincipal principal) {
        return ApiResponse.ok(libraryService.listRecent(principal.userId()));
    }

    @GetMapping("/trash")
    public ApiResponse<List<LibraryDtos.DocumentDto>> listTrash(@AuthenticationPrincipal UserPrincipal principal) {
        return ApiResponse.ok(libraryService.listTrash(principal.userId()));
    }

    @PostMapping("/documents/{id}/restore")
    public ApiResponse<LibraryDtos.DocumentDto> restoreDocument(
            @AuthenticationPrincipal UserPrincipal principal,
            @PathVariable String id
    ) {
        return ApiResponse.ok("Document restored", libraryService.restoreDocument(principal.userId(), id));
    }

    @DeleteMapping("/documents/{id}")
    public ApiResponse<Void> softDeleteDocument(
            @AuthenticationPrincipal UserPrincipal principal,
            @PathVariable String id
    ) {
        libraryService.softDeleteDocument(principal.userId(), id);
        return ApiResponse.ok("Document moved to trash", null);
    }

    @DeleteMapping("/trash/{id}")
    public ApiResponse<Void> permanentDeleteDocument(
            @AuthenticationPrincipal UserPrincipal principal,
            @PathVariable String id
    ) {
        libraryService.permanentDeleteDocument(principal.userId(), id);
        return ApiResponse.ok("Document permanently deleted", null);
    }

    @DeleteMapping("/trash")
    public ApiResponse<Void> emptyTrash(@AuthenticationPrincipal UserPrincipal principal) {
        libraryService.emptyTrash(principal.userId());
        return ApiResponse.ok("Trash emptied", null);
    }

    @GetMapping("/folders")
    public ApiResponse<List<LibraryDtos.FolderDto>> listFolders(@AuthenticationPrincipal UserPrincipal principal) {
        return ApiResponse.ok(libraryService.listFolders(principal.userId()));
    }

    @PostMapping("/folders")
    public ApiResponse<LibraryDtos.FolderDto> saveFolder(
            @AuthenticationPrincipal UserPrincipal principal,
            @Valid @RequestBody LibraryDtos.FolderDto dto
    ) {
        return ApiResponse.ok("Folder saved", libraryService.saveFolder(principal.userId(), dto));
    }

    @DeleteMapping("/folders/{id}")
    public ApiResponse<Void> deleteFolder(@AuthenticationPrincipal UserPrincipal principal, @PathVariable String id) {
        libraryService.deleteFolder(principal.userId(), id);
        return ApiResponse.ok("Folder deleted", null);
    }

    @GetMapping("/tags")
    public ApiResponse<List<LibraryDtos.TagDto>> listTags(@AuthenticationPrincipal UserPrincipal principal) {
        return ApiResponse.ok(libraryService.listTags(principal.userId()));
    }

    @PostMapping("/tags")
    public ApiResponse<LibraryDtos.TagDto> saveTag(
            @AuthenticationPrincipal UserPrincipal principal,
            @Valid @RequestBody LibraryDtos.TagDto dto
    ) {
        return ApiResponse.ok("Tag saved", libraryService.saveTag(principal.userId(), dto));
    }

    @DeleteMapping("/tags/{id}")
    public ApiResponse<Void> deleteTag(@AuthenticationPrincipal UserPrincipal principal, @PathVariable String id) {
        libraryService.deleteTag(principal.userId(), id);
        return ApiResponse.ok("Tag deleted", null);
    }

    @PutMapping("/documents/{id}/tags")
    public ApiResponse<Void> assignTags(
            @AuthenticationPrincipal UserPrincipal principal,
            @PathVariable String id,
            @RequestBody List<String> tagIds
    ) {
        libraryService.assignTags(principal.userId(), id, tagIds);
        return ApiResponse.ok("Document tags updated", null);
    }

    @GetMapping("/documents/{docId}/bookmarks")
    public ApiResponse<List<LibraryDtos.BookmarkDto>> listBookmarks(
            @AuthenticationPrincipal UserPrincipal principal,
            @PathVariable String docId
    ) {
        return ApiResponse.ok(libraryService.listBookmarks(principal.userId(), docId));
    }

    @PostMapping("/bookmarks")
    public ApiResponse<LibraryDtos.BookmarkDto> saveBookmark(
            @AuthenticationPrincipal UserPrincipal principal,
            @Valid @RequestBody LibraryDtos.BookmarkDto dto
    ) {
        return ApiResponse.ok("Bookmark saved", libraryService.saveBookmark(principal.userId(), dto));
    }

    @DeleteMapping("/bookmarks/{id}")
    public ApiResponse<Void> deleteBookmark(@AuthenticationPrincipal UserPrincipal principal, @PathVariable String id) {
        libraryService.deleteBookmark(principal.userId(), id);
        return ApiResponse.ok("Bookmark deleted", null);
    }

    @GetMapping("/documents/{docId}/annotations")
    public ApiResponse<List<LibraryDtos.AnnotationDto>> listAnnotations(
            @AuthenticationPrincipal UserPrincipal principal,
            @PathVariable String docId
    ) {
        return ApiResponse.ok(libraryService.listAnnotations(principal.userId(), docId));
    }

    @PostMapping("/annotations")
    public ApiResponse<LibraryDtos.AnnotationDto> saveAnnotation(
            @AuthenticationPrincipal UserPrincipal principal,
            @Valid @RequestBody LibraryDtos.AnnotationDto dto
    ) {
        return ApiResponse.ok("Annotation saved", libraryService.saveAnnotation(principal.userId(), dto));
    }

    @DeleteMapping("/annotations/{id}")
    public ApiResponse<Void> deleteAnnotation(@AuthenticationPrincipal UserPrincipal principal, @PathVariable String id) {
        libraryService.deleteAnnotation(principal.userId(), id);
        return ApiResponse.ok("Annotation deleted", null);
    }

    @GetMapping("/operations")
    public ApiResponse<PagedResponse<LibraryDtos.OperationHistoryDto>> listOperations(
            @AuthenticationPrincipal UserPrincipal principal,
            @RequestParam(defaultValue = "0") int page,
            @RequestParam(defaultValue = "50") int size
    ) {
        return ApiResponse.ok(libraryService.listOperationHistory(principal.userId(), page, size));
    }

    @PostMapping("/operations")
    public ApiResponse<LibraryDtos.OperationHistoryDto> recordOperation(
            @AuthenticationPrincipal UserPrincipal principal,
            @Valid @RequestBody LibraryDtos.OperationHistoryDto dto
    ) {
        return ApiResponse.ok("Operation recorded", libraryService.recordOperation(principal.userId(), dto));
    }

    @PostMapping("/documents/{id}/duplicate")
    public ApiResponse<LibraryDtos.DocumentDto> duplicateDocument(
            @AuthenticationPrincipal UserPrincipal principal,
            @PathVariable String id
    ) {
        return ApiResponse.ok("Document duplicated", libraryService.duplicateDocument(principal.userId(), id));
    }

    @DeleteMapping("/recent")
    public ApiResponse<Void> clearRecent(@AuthenticationPrincipal UserPrincipal principal) {
        libraryService.clearReadingHistory(principal.userId());
        return ApiResponse.ok("Reading history cleared", null);
    }

    @PostMapping("/trash/purge-expired")
    public ApiResponse<Map<String, Integer>> purgeExpiredTrash(@AuthenticationPrincipal UserPrincipal principal) {
        int count = libraryService.purgeExpiredTrashForUser(principal.userId());
        return ApiResponse.ok("Expired trash purged", Map.of("purgedCount", count));
    }

    @PostMapping(value = "/documents/{id}/file", consumes = MediaType.MULTIPART_FORM_DATA_VALUE)
    public ApiResponse<Map<String, Object>> uploadDocumentFile(
            @AuthenticationPrincipal UserPrincipal principal,
            @PathVariable String id,
            @RequestPart("file") MultipartFile file,
            @RequestParam(required = false) String checksum
    ) throws IOException {
        String name = file.getOriginalFilename() != null ? file.getOriginalFilename() : id + ".pdf";
        byte[] bytes = file.getBytes();
        libraryService.uploadDocumentFile(principal.userId(), id, name, checksum, bytes);
        return ApiResponse.ok("PDF file uploaded", Map.of("documentId", id, "fileSize", bytes.length));
    }

    @GetMapping("/documents/{id}/file")
    public ResponseEntity<byte[]> downloadDocumentFile(
            @AuthenticationPrincipal UserPrincipal principal,
            @PathVariable String id
    ) {
        byte[] bytes = libraryService.downloadDocumentFile(principal.userId(), id);
        return ResponseEntity.ok()
                .header(HttpHeaders.CONTENT_DISPOSITION, "attachment; filename=" + id + ".pdf")
                .contentType(MediaType.APPLICATION_PDF)
                .body(bytes);
    }

    @GetMapping("/documents/{docId}/notes")
    public ApiResponse<List<LibraryDtos.DocumentNoteDto>> listNotes(
            @AuthenticationPrincipal UserPrincipal principal,
            @PathVariable String docId
    ) {
        return ApiResponse.ok(libraryService.listNotes(principal.userId(), docId));
    }

    @PostMapping("/notes")
    public ApiResponse<LibraryDtos.DocumentNoteDto> saveNote(
            @AuthenticationPrincipal UserPrincipal principal,
            @Valid @RequestBody LibraryDtos.DocumentNoteDto dto
    ) {
        return ApiResponse.ok("Note saved", libraryService.saveNote(principal.userId(), dto));
    }

    @DeleteMapping("/notes/{id}")
    public ApiResponse<Void> deleteNote(
            @AuthenticationPrincipal UserPrincipal principal,
            @PathVariable String id
    ) {
        libraryService.deleteNote(principal.userId(), id);
        return ApiResponse.ok("Note deleted", null);
    }

    @GetMapping("/reading/goals")
    public ApiResponse<LibraryDtos.ReadingGoalDto> getReadingGoal(@AuthenticationPrincipal UserPrincipal principal) {
        return ApiResponse.ok(libraryService.getReadingGoal(principal.userId()));
    }

    @PutMapping("/reading/goals")
    public ApiResponse<LibraryDtos.ReadingGoalDto> saveReadingGoal(
            @AuthenticationPrincipal UserPrincipal principal,
            @RequestBody LibraryDtos.ReadingGoalDto dto
    ) {
        return ApiResponse.ok("Reading goal saved", libraryService.saveReadingGoal(principal.userId(), dto));
    }

    @GetMapping("/reading/activity")
    public ApiResponse<List<LibraryDtos.ReadingSessionDto>> listReadingActivity(@AuthenticationPrincipal UserPrincipal principal) {
        return ApiResponse.ok(libraryService.listReadingSessions(principal.userId()));
    }

    @PostMapping("/reading/activity")
    public ApiResponse<LibraryDtos.ReadingSessionDto> recordReadingActivity(
            @AuthenticationPrincipal UserPrincipal principal,
            @Valid @RequestBody LibraryDtos.ReadingSessionDto dto
    ) {
        return ApiResponse.ok("Reading activity recorded", libraryService.recordReadingSession(principal.userId(), dto));
    }
}
