package com.readnext.controller;

import com.readnext.dto.ApiResponse;
import com.readnext.dto.LibraryDtos;
import com.readnext.dto.PagedResponse;
import com.readnext.security.UserPrincipal;
import com.readnext.service.LibraryService;
import jakarta.validation.Valid;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.web.bind.annotation.*;

import java.util.List;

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
}
