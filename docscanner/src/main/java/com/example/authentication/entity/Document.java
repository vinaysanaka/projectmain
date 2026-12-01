package com.example.authentication.entity;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.GeneratedValue;
import jakarta.persistence.GenerationType;
import jakarta.persistence.Id;
import jakarta.persistence.Table;

import java.time.LocalDateTime;

@Entity
@Table(name = "documents")
public class Document {

    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    private Long id;

    @Column(nullable = false, length = 120)
    private String title;

    @Column(nullable = false, length = 1024)
    private String filePath;

    @Column(nullable = false, length = 254)
    private String ownerEmail;

    @Column(nullable = false)
    private int pageCount;

    @Column(nullable = false)
    private long fileSize;

    @Column(nullable = false)
    private LocalDateTime createdAt;

    protected Document() {
    }

    public Document(
            String title,
            String filePath,
            String ownerEmail,
            int pageCount,
            long fileSize,
            LocalDateTime createdAt
    ) {
        this.title = title;
        this.filePath = filePath;
        this.ownerEmail = ownerEmail;
        this.pageCount = pageCount;
        this.fileSize = fileSize;
        this.createdAt = createdAt;
    }

    public Long getId() {
        return id;
    }

    public String getTitle() {
        return title;
    }

    public String getFilePath() {
        return filePath;
    }

    public String getOwnerEmail() {
        return ownerEmail;
    }

    public int getPageCount() {
        return pageCount;
    }

    public long getFileSize() {
        return fileSize;
    }

    public LocalDateTime getCreatedAt() {
        return createdAt;
    }
}
