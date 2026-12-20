package com.sudanmarket.shared.storage;

import com.sudanmarket.shared.error.ApiException;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.stereotype.Service;
import org.springframework.web.multipart.MultipartFile;

import java.io.IOException;
import java.io.InputStream;
import java.nio.file.Files;
import java.nio.file.Path;
import java.nio.file.Paths;
import java.nio.file.StandardCopyOption;
import java.util.Set;
import java.util.UUID;

@Service
@ConditionalOnProperty(name = "app.storage.type", havingValue = "local", matchIfMissing = true)
public class LocalFileStorage implements FileStorage {

    private static final Set<String> ALLOWED_CONTENT_TYPES = Set.of(
            "image/jpeg", "image/png", "image/webp", "application/pdf");

    private final Path root;

    public LocalFileStorage(@Value("${app.storage.local-dir:./uploads}") String localDir) {
        this.root = Paths.get(localDir).toAbsolutePath().normalize();
    }

    @Override
    public String store(MultipartFile file, String folder) {
        if (file == null || file.isEmpty()) {
            throw ApiException.validation("الملف مطلوب");
        }
        String contentType = file.getContentType();
        if (contentType == null || !ALLOWED_CONTENT_TYPES.contains(contentType)) {
            throw ApiException.badRequest("VALIDATION_FILE_TYPE", "نوع الملف غير مدعوم (JPEG/PNG/WEBP/PDF فقط)");
        }
        String original = file.getOriginalFilename() == null ? "file" : file.getOriginalFilename();
        String safeName = original.replaceAll("[^A-Za-z0-9._-]", "_");
        String filename = UUID.randomUUID() + "-" + safeName;
        try {
            Path dir = root.resolve(folder).normalize();
            if (!dir.startsWith(root)) {
                throw ApiException.validation("مسار غير صالح");
            }
            Files.createDirectories(dir);
            try (InputStream in = file.getInputStream()) {
                Files.copy(in, dir.resolve(filename), StandardCopyOption.REPLACE_EXISTING);
            }
            return "local:" + folder + "/" + filename;
        } catch (IOException e) {
            throw ApiException.internal("STORAGE_ERROR", "تعذر حفظ الملف");
        }
    }

    @Override
    public String presign(String storageKey) {
        if (storageKey == null) {
            return null;
        }
        String key = storageKey.startsWith("local:") ? storageKey.substring("local:".length()) : storageKey;
        return "/uploads/" + key;
    }
}
