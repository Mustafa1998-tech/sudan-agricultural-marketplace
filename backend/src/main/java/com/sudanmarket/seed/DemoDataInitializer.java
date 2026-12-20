package com.sudanmarket.seed;

import com.sudanmarket.catalog.domain.Category;
import com.sudanmarket.catalog.domain.CategoryRepository;
import com.sudanmarket.catalog.domain.Inventory;
import com.sudanmarket.catalog.domain.InventoryRepository;
import com.sudanmarket.catalog.domain.Product;
import com.sudanmarket.catalog.domain.ProductRepository;
import com.sudanmarket.catalog.domain.ProductStatus;
import com.sudanmarket.catalog.domain.Unit;
import com.sudanmarket.identity.domain.AccountType;
import com.sudanmarket.identity.domain.Role;
import com.sudanmarket.identity.domain.User;
import com.sudanmarket.identity.domain.UserRepository;
import com.sudanmarket.sellers.domain.Farm;
import com.sudanmarket.sellers.domain.FarmRepository;
import com.sudanmarket.sellers.domain.SellerProfile;
import com.sudanmarket.sellers.domain.SellerProfileRepository;
import com.sudanmarket.sellers.domain.SellerStatus;
import com.sudanmarket.sellers.domain.Store;
import com.sudanmarket.sellers.domain.StoreRepository;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.boot.CommandLineRunner;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.stereotype.Component;
import org.springframework.transaction.annotation.Transactional;

@Component
@ConditionalOnProperty(name = "app.seed.enabled", havingValue = "true")
@RequiredArgsConstructor
@Slf4j
public class DemoDataInitializer implements CommandLineRunner {

    private final UserRepository userRepository;
    private final PasswordEncoder passwordEncoder;
    private final CategoryRepository categoryRepository;
    private final SellerProfileRepository sellerRepository;
    private final FarmRepository farmRepository;
    private final StoreRepository storeRepository;
    private final ProductRepository productRepository;
    private final InventoryRepository inventoryRepository;

    @Override
    @Transactional
    public void run(String... args) {
        if (userRepository.count() > 0) {
            log.info("Seed skipped: database already contains users");
            return;
        }
        user("مدير المنصة", "admin@sudanmarket.local", "Admin123!", Role.PLATFORM_ADMIN);
        user("مسؤول العمليات", "ops@sudanmarket.local", "Ops123!", Role.OPERATIONS_ADMIN);
        user("المسؤول المالي", "finance@sudanmarket.local", "Finance123!", Role.FINANCIAL_ADMIN);
        User sellerUser = user("مزارع دنقلا", "seller@sudanmarket.local", "Seller123!", Role.SELLER);
        user("مشتري تجريبي", "buyer@sudanmarket.local", "Buyer123!", Role.BUYER);
        user("مشتري ثانٍ", "buyer2@sudanmarket.local", "Buyer123!", Role.BUYER);

        Category grains = category("حبوب", "الحبوب والبقوليات", "grains", 1);
        Category vegetables = category("خضروات", "الخضروات الطازجة", "vegetables", 2);
        Category dates = category("فواكه وتمور", "الفواكه والتمور", "dates", 3);
        Category inputs = category("بذور ومدخلات", "البذور ومدخلات الإنتاج", "seeds-inputs", 4);

        SellerProfile seller = new SellerProfile();
        seller.setUserId(sellerUser.getId());
        seller.setBusinessName("مزرعة دنقلا النموذجية");
        seller.setDescription("مزرعة عائلية في الولاية الشمالية تنتج الحبوب والتمور والخضروات.");
        seller.setCity("دنقلا");
        seller.setContactPhone("+249900000000");
        seller.setStatus(SellerStatus.APPROVED);
        sellerRepository.save(seller);

        Farm farm = new Farm();
        farm.setSellerId(seller.getId());
        farm.setName("مزرعة دنقلا الأولى");
        farm.setCity("دنقلا");
        farm.setLatitude(19.17);
        farm.setLongitude(30.48);
        farm.setSizeNote("20 فداناً");
        farm.setDescription("أرض طميية على النيل مخصصة للحبوب والتمور.");
        farmRepository.save(farm);

        Store store = new Store();
        store.setSellerId(seller.getId());
        store.setName("متجر مزرعة دنقلا");
        store.setSlug("dongola-model-farm");
        store.setDescription("محاصيل طازجة من قلب الولاية الشمالية.");
        store.setCity("دنقلا");
        store.setLatitude(19.17);
        store.setLongitude(30.48);
        storeRepository.save(store);

        product("قمح بلدي", grains, Unit.KG, 85_000, 500, store, seller);
        product("تمر سكري", dates, Unit.KG, 240_000, 200, store, seller);
        product("بصل أحمر", vegetables, Unit.KG, 45_000, 300, store, seller);
        product("عسل طبيعي - كمية أخيرة", inputs, Unit.PIECE, 900_000, 1, store, seller);

        log.info("Demo data seeded. Accounts: admin@sudanmarket.local/Admin123! | ops@sudanmarket.local/Ops123! | "
                + "finance@sudanmarket.local/Finance123! | seller@sudanmarket.local/Seller123! | "
                + "buyer@sudanmarket.local/Buyer123! | buyer2@sudanmarket.local/Buyer123!");
    }

    private User user(String name, String email, String password, Role role) {
        User u = new User();
        u.setFullName(name);
        u.setEmail(email);
        u.setPhone("+249900000000");
        u.setPasswordHash(passwordEncoder.encode(password));
        u.setRole(role);
        u.setAccountType(AccountType.INDIVIDUAL);
        u.setEnabled(true);
        return userRepository.save(u);
    }

    private Category category(String nameAr, String nameEn, String slug, int sortOrder) {
        Category c = new Category();
        c.setNameAr(nameAr);
        c.setNameEn(nameEn);
        c.setSlug(slug);
        c.setSortOrder(sortOrder);
        c.setActive(true);
        return categoryRepository.save(c);
    }

    private void product(String name, Category category, Unit unit, long priceMinor, long stock,
                         Store store, SellerProfile seller) {
        Product p = new Product();
        p.setStoreId(store.getId());
        p.setSellerId(seller.getId());
        p.setCategoryId(category.getId());
        p.setName(name);
        p.setDescription(name + " من دنقلا — جودة مزرعة مباشرة.");
        p.setUnit(unit);
        p.setPriceMinor(priceMinor);
        p.setStatus(ProductStatus.PUBLISHED);
        productRepository.save(p);

        Inventory inventory = new Inventory();
        inventory.setProductId(p.getId());
        inventory.setTotalQty(stock);
        inventoryRepository.save(inventory);
    }
}
