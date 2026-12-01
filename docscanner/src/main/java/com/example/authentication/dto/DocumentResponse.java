package com.example.authentication.dto;

import com.example.authentication.entity.Document;

import java.time.LocalDateTime;

public record DocumentResponse(
        Long id,
        String title,
        int pageCount,
        long fileSize,
        LocalDateTime createdAt
) {
    public static DocumentResponse from(Document document) {
        return new DocumentResponse(
                document.getId(),
                document.getTitle(),
                document.getPageCount(),
                document.getFileSize(),
                document.getCreatedAt()
        );
    }
}
