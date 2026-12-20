package com.sudanmarket.shared.storage;

import com.sudanmarket.shared.error.ApiException;
import io.minio.BucketExistsArgs;
import io.minio.GetPresignedObjectUrlArgs;
import io.minio.MinioClient;
import io.minio.PutObjectArgs;
import io.minio.http.Method;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.stereotype.Service;
import org.springframework.web.multipart.MultipartFile;

import java.io.InputStream;
import java.util.Set;
import java.util.UUID;
import java.util.concurrent.TimeUnit;

@Service
@ConditionalOnProperty(name = "app.storage.type", havingValue = "s3")
public class S3FileStorage implements FileStorage {

    private static final Set<String> ALLOWED_CONTENT_TYPES = Set.of(
            "image/jpeg", "image/png", "image/webp", "application/pdf");

    private final MinioClient client;
    private final MinioClient signClient;
    private final String bucket;
    private volatile boolean bucketReady = false;

    public S3FileStorage(@Value("${app.storage.endpoint}") String endpoint,
                         @Value("${app.storage.public-endpoint:}") String publicEndpoint,
                         @Value("${app.storage.region:us-east-1}") String region,
                         @Value("${app.storage.access-key}") String accessKey,
                         @Value("${app.storage.secret-key}") String secretKey,
                         @Value("${app.storage.bucket}") String bucket) {
        // Region is pinned so presigning is fully offline (no bucket-location lookup).
        this.client = MinioClient.builder().endpoint(endpoint).region(region)
                .credentials(accessKey, secretKey).build();
        // Presigned URLs are signed for an exact host, so the browser-facing endpoint
        // must be used at signing time - not the internal Docker service name.
        this.signClient = (publicEndpoint == null || publicEndpoint.isBlank() || publicEndpoint.equals(endpoint))
                ? this.client
                : MinioClient.builder().endpoint(publicEndpoint).region(region)
                        .credentials(accessKey, secretKey).build();
        this.bucket = bucket;
    }

    private synchronized void ensureBucket() {
        if (bucketReady) {
            return;
        }
        try {
            boolean exists = client.bucketExists(BucketExistsArgs.builder().bucket(bucket).build());
            if (!exists) {
                client.makeBucket(io.minio.MakeBucketArgs.builder().bucket(bucket).build());
            }
            bucketReady = true;
        } catch (Exception e) {
            throw ApiException.internal("STORAGE_ERROR", "تعذر الاتصال بمخزن الملفات");
        }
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
        ensureBucket();
        String original = file.getOriginalFilename() == null ? "file" : file.getOriginalFilename();
        String safeName = original.replaceAll("[^A-Za-z0-9._-]", "_");
        String objectName = folder + "/" + UUID.randomUUID() + "-" + safeName;
        try (InputStream in = file.getInputStream()) {
            client.putObject(PutObjectArgs.builder()
                    .bucket(bucket).object(objectName)
                    .stream(in, file.getSize(), -1)
                    .contentType(contentType)
                    .build());
            return "s3:" + bucket + "/" + objectName;
        } catch (Exception e) {
            throw ApiException.internal("STORAGE_ERROR", "تعذر رفع الملف");
        }
    }

    @Override
    public String presign(String storageKey) {
        if (storageKey == null) {
            return null;
        }
        String prefix = "s3:" + bucket + "/";
        String object = storageKey.startsWith(prefix) ? storageKey.substring(prefix.length()) : storageKey;
        try {
            return signClient.getPresignedObjectUrl(GetPresignedObjectUrlArgs.builder()
                    .method(Method.GET).bucket(bucket).object(object)
                    .expiry(1, TimeUnit.HOURS)
                    .build());
        } catch (Exception e) {
            return storageKey;
        }
    }
}
