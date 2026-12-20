package com.sudanmarket.shared.settings;

import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.time.Instant;
import java.util.LinkedHashMap;
import java.util.Map;
import java.util.Set;

@Service
@RequiredArgsConstructor
public class PlatformSettingsService {

    public static final Set<String> WHITELIST = Set.of(
            "commission_bps", "reservation_ttl_minutes", "payment_verification_grace_hours",
            "dispute_window_days", "settlement_min_minor", "currency_code");

    private final PlatformSettingRepository repository;

    public String getString(String key, String fallback) {
        return repository.findById(key).map(PlatformSetting::getSettingValue).orElse(fallback);
    }

    public long getLong(String key, long fallback) {
        try {
            return Long.parseLong(getString(key, String.valueOf(fallback)));
        } catch (NumberFormatException e) {
            return fallback;
        }
    }

    public int getInt(String key, int fallback) {
        return (int) getLong(key, fallback);
    }

    public Map<String, String> all() {
        Map<String, String> map = new LinkedHashMap<>();
        repository.findAll().forEach(s -> map.put(s.getSettingKey(), s.getSettingValue()));
        return map;
    }

    @Transactional
    public void update(Map<String, String> values) {
        values.forEach((key, value) -> {
            if (!WHITELIST.contains(key)) {
                throw new IllegalArgumentException("Setting not allowed: " + key);
            }
            PlatformSetting setting = repository.findById(key).orElseGet(PlatformSetting::new);
            setting.setSettingKey(key);
            setting.setSettingValue(value);
            setting.setUpdatedAt(Instant.now());
            repository.save(setting);
        });
    }
}
