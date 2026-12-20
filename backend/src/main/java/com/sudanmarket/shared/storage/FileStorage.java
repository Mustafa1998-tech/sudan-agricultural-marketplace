package com.sudanmarket.shared.storage;

import org.springframework.web.multipart.MultipartFile;

public interface FileStorage {

    /** Stores the file and returns a storage key (local:path or s3:bucket/object). */
    String store(MultipartFile file, String folder);

    /** Returns a URL the client can use to read the stored object. */
    String presign(String storageKey);
}
