package com.sudanmarket.commerce;

import com.sudanmarket.catalog.domain.Category;
import com.sudanmarket.catalog.domain.CategoryRepository;
import com.sudanmarket.catalog.domain.Inventory;
import com.sudanmarket.catalog.domain.InventoryRepository;
import com.sudanmarket.catalog.domain.Product;
import com.sudanmarket.catalog.domain.ProductRepository;
import com.sudanmarket.catalog.domain.ProductStatus;
import com.sudanmarket.catalog.domain.Unit;
import com.sudanmarket.commerce.api.CommerceDtos.CheckoutRequest;
import com.sudanmarket.commerce.application.CheckoutService;
import com.sudanmarket.commerce.domain.Cart;
import com.sudanmarket.commerce.domain.CartItem;
import com.sudanmarket.commerce.domain.CartItemRepository;
import com.sudanmarket.commerce.domain.CartRepository;
import com.sudanmarket.identity.domain.AccountType;
import com.sudanmarket.identity.domain.Role;
import com.sudanmarket.identity.domain.User;
import com.sudanmarket.identity.domain.UserRepository;
import com.sudanmarket.sellers.domain.SellerProfile;
import com.sudanmarket.sellers.domain.SellerProfileRepository;
import com.sudanmarket.sellers.domain.SellerStatus;
import com.sudanmarket.sellers.domain.Store;
import com.sudanmarket.sellers.domain.StoreRepository;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.test.context.DynamicPropertyRegistry;
import org.springframework.test.context.DynamicPropertySource;
import org.testcontainers.containers.PostgreSQLContainer;
import org.testcontainers.junit.jupiter.Container;
import org.testcontainers.junit.jupiter.Testcontainers;
import org.testcontainers.utility.DockerImageName;

import java.util.ArrayList;
import java.util.List;
import java.util.UUID;
import java.util.concurrent.Callable;
import java.util.concurrent.CountDownLatch;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;
import java.util.concurrent.Future;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertTrue;

/**
 * Real database concurrency test: two buyers check out the last unit at the same
 * time. The pessimistic row lock must let exactly one succeed and never oversell.
 */
@SpringBootTest
@Testcontainers(disabledWithoutDocker = true)
@ActiveProfiles("testcontainers")
class CheckoutConcurrencyTest {

    @Container
    static PostgreSQLContainer<?> postgres = new PostgreSQLContainer<>(
            DockerImageName.parse("postgis/postgis:17-3.5").asCompatibleSubstituteFor("postgres"))
            .withDatabaseName("sudanmarket")
            .withUsername("test")
            .withPassword("test");

    @DynamicPropertySource
    static void datasource(DynamicPropertyRegistry registry) {
        registry.add("spring.datasource.url", postgres::getJdbcUrl);
        registry.add("spring.datasource.username", postgres::getUsername);
        registry.add("spring.datasource.password", postgres::getPassword);
    }

    @Autowired
    private CheckoutService checkoutService;
    @Autowired
    private UserRepository userRepository;
    @Autowired
    private CategoryRepository categoryRepository;
    @Autowired
    private SellerProfileRepository sellerRepository;
    @Autowired
    private StoreRepository storeRepository;
    @Autowired
    private ProductRepository productRepository;
    @Autowired
    private InventoryRepository inventoryRepository;
    @Autowired
    private CartRepository cartRepository;
    @Autowired
    private CartItemRepository cartItemRepository;

    private record Outcome(boolean ok, String code) {
    }

    @Test
    void onlyOneBuyerCanBuyTheLastUnit() throws Exception {
        User buyer1 = user("Buyer One", "conc1-" + UUID.randomUUID() + "@test.local");
        User buyer2 = user("Buyer Two", "conc2-" + UUID.randomUUID() + "@test.local");
        User sellerUser = user("Seller", "conc-seller-" + UUID.randomUUID() + "@test.local");

        Category category = new Category();
        category.setNameAr("اختبار");
        category.setSlug("test-" + UUID.randomUUID());
        categoryRepository.save(category);

        SellerProfile seller = new SellerProfile();
        seller.setUserId(sellerUser.getId());
        seller.setBusinessName("Test Seller");
        seller.setStatus(SellerStatus.APPROVED);
        sellerRepository.save(seller);

        Store store = new Store();
        store.setSellerId(seller.getId());
        store.setName("Test Store");
        store.setSlug("test-store-" + UUID.randomUUID());
        storeRepository.save(store);

        Product product = new Product();
        product.setStoreId(store.getId());
        product.setSellerId(seller.getId());
        product.setCategoryId(category.getId());
        product.setName("Last Unit Product");
        product.setUnit(Unit.KG);
        product.setPriceMinor(10_000);
        product.setStatus(ProductStatus.PUBLISHED);
        productRepository.save(product);

        Inventory inventory = new Inventory();
        inventory.setProductId(product.getId());
        inventory.setTotalQty(1);
        inventoryRepository.save(inventory);

        addToCart(buyer1.getId(), product.getId());
        addToCart(buyer2.getId(), product.getId());

        CountDownLatch start = new CountDownLatch(1);
        ExecutorService pool = Executors.newFixedThreadPool(2);
        try {
            List<Callable<Outcome>> tasks = List.of(buyerTask(buyer1.getId(), start), buyerTask(buyer2.getId(), start));
            List<Future<Outcome>> futures = new ArrayList<>();
            for (Callable<Outcome> task : tasks) {
                futures.add(pool.submit(task));
            }
            start.countDown();
            List<Outcome> outcomes = new ArrayList<>();
            for (Future<Outcome> future : futures) {
                outcomes.add(future.get());
            }
            long successes = outcomes.stream().filter(Outcome::ok).count();
            assertEquals(1, successes, "exactly one buyer must win the last unit");
            Outcome loser = outcomes.stream().filter(o -> !o.ok()).findFirst().orElseThrow();
            assertEquals("INVENTORY_INSUFFICIENT", loser.code());
        } finally {
            pool.shutdownNow();
        }

        Inventory after = inventoryRepository.findByProductId(product.getId()).orElseThrow();
        assertEquals(0, after.available(), "no overselling: available must be 0");
        assertEquals(1, after.getReservedQty(), "the winner reserved the single unit");
        assertTrue(after.getSoldQty() == 0);
    }

    private Callable<Outcome> buyerTask(UUID buyerId, CountDownLatch start) {
        return () -> {
            start.await();
            try {
                checkoutService.checkout(buyerId, UUID.randomUUID().toString(), new CheckoutRequest(
                        "Buyer", "+249900000000", "Dongola", "Test Address", null, "BANK_TRANSFER"));
                return new Outcome(true, null);
            } catch (com.sudanmarket.shared.error.ApiException e) {
                return new Outcome(false, e.getCode());
            }
        };
    }

    private User user(String name, String email) {
        User user = new User();
        user.setFullName(name);
        user.setEmail(email);
        user.setPasswordHash("not-used-in-this-test");
        user.setRole(Role.BUYER);
        user.setAccountType(AccountType.INDIVIDUAL);
        return userRepository.save(user);
    }

    private void addToCart(UUID userId, UUID productId) {
        Cart cart = new Cart();
        cart.setUserId(userId);
        cart = cartRepository.save(cart);
        CartItem item = new CartItem();
        item.setCartId(cart.getId());
        item.setProductId(productId);
        item.setQuantity(1);
        cartItemRepository.save(item);
    }
}
