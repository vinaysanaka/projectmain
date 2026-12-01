package com.example.authentication.controller;

import com.example.authentication.dto.DocumentResponse;
import com.example.authentication.service.DocumentService;
import org.springframework.core.io.FileSystemResource;
import org.springframework.core.io.Resource;
import org.springframework.http.ContentDisposition;
import org.springframework.http.HttpHeaders;
import org.springframework.http.HttpStatus;
import org.springframework.http.MediaType;
import org.springframework.http.ResponseEntity;
import org.springframework.security.core.Authentication;
import org.springframework.web.bind.annotation.DeleteMapping;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;
import org.springframework.web.multipart.MultipartFile;
import org.springframework.web.server.ResponseStatusException;

import java.nio.file.Path;
import java.util.List;

@RestController
@RequestMapping("/api/documents")
public class DocumentController {

    private final DocumentService documentService;

    public DocumentController(DocumentService documentService) {
        this.documentService = documentService;
    }

    @PostMapping("/convert")
    public ResponseEntity<DocumentResponse> convert(
            @RequestParam(value = "files", required = false) List<MultipartFile> files,
            @RequestParam(value = "file", required = false) MultipartFile file,
            Authentication authentication
    ) {
        if (files != null && file != null) {
            throw new ResponseStatusException(
                    HttpStatus.BAD_REQUEST,
                    "Send either the 'file' field or repeated 'files' fields, not both."
            );
        }
        List<MultipartFile> uploads = files != null ? files : file == null ? List.of() : List.of(file);
        return ResponseEntity.ok(documentService.convertAndSave(uploads, authentication.getName()));
    }

    @GetMapping
    public List<DocumentResponse> list(Authentication authentication) {
        return documentService.listForOwner(authentication.getName());
    }

    @GetMapping("/{id}/download")
    public ResponseEntity<Resource> download(
            @PathVariable Long id,
            Authentication authentication
    ) {
        Path path = documentService.getPdfPath(id, authentication.getName());
        String filename = path.getFileName().toString();
        return ResponseEntity.ok()
                .contentType(MediaType.APPLICATION_PDF)
                .header(
                        HttpHeaders.CONTENT_DISPOSITION,
                        ContentDisposition.attachment().filename(filename).build().toString()
                )
                .body(new FileSystemResource(path));
    }

    @DeleteMapping("/{id}")
    public ResponseEntity<Void> delete(
            @PathVariable Long id,
            Authentication authentication
    ) {
        documentService.delete(id, authentication.getName());
        return ResponseEntity.noContent().build();
    }
}
