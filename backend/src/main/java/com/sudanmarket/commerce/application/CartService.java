package com.sudanmarket.commerce.application;

import com.sudanmarket.catalog.domain.InventoryRepository;
import com.sudanmarket.catalog.domain.Product;
import com.sudanmarket.catalog.domain.ProductRepository;
import com.sudanmarket.commerce.api.CommerceDtos.AddCartItemRequest;
import com.sudanmarket.commerce.api.CommerceDtos.CartItemView;
import com.sudanmarket.commerce.api.CommerceDtos.CartView;
import com.sudanmarket.commerce.api.CommerceDtos.UpdateCartItemRequest;
import com.sudanmarket.commerce.domain.Cart;
import com.sudanmarket.commerce.domain.CartItem;
import com.sudanmarket.commerce.domain.CartItemRepository;
import com.sudanmarket.commerce.domain.CartRepository;
import com.sudanmarket.catalog.domain.ProductStatus;
import com.sudanmarket.shared.error.ApiException;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.util.List;
import java.util.Map;
import java.util.UUID;
import java.util.function.Function;
import java.util.stream.Collectors;

@Service
@RequiredArgsConstructor
public class CartService {

    private final CartRepository cartRepository;
    private final CartItemRepository cartItemRepository;
    private final ProductRepository productRepository;
    private final InventoryRepository inventoryRepository;

    private Cart getOrCreate(UUID userId) {
        return cartRepository.findByUserId(userId).orElseGet(() -> {
            Cart cart = new Cart();
            cart.setUserId(userId);
            return cartRepository.save(cart);
        });
    }

    public CartView view(UUID userId) {
        Cart cart = getOrCreate(userId);
        List<CartItem> items = cartItemRepository.findByCartIdOrderByCreatedAtAsc(cart.getId());
        Map<UUID, Product> products = productRepository.findAllById(
                        items.stream().map(CartItem::getProductId).toList()).stream()
                .collect(Collectors.toMap(Product::getId, Function.identity()));
        List<CartItemView> views = items.stream()
                .filter(i -> products.containsKey(i.getProductId()))
                .map(i -> {
                    Product p = products.get(i.getProductId());
                    return new CartItemView(i.getId(), p.getId(), p.getName(), p.getUnit().name(),
                            p.getPriceMinor(), i.getQuantity(), p.getPriceMinor() * i.getQuantity());
                }).toList();
        long total = views.stream().mapToLong(CartItemView::lineTotalMinor).sum();
        return new CartView(views, total, views.size());
    }

    @Transactional
    public CartView add(UUID userId, AddCartItemRequest request) {
        Product product = productRepository.findById(request.productId())
                .filter(p -> p.getStatus() == ProductStatus.PUBLISHED)
                .orElseThrow(() -> ApiException.notFound("PRODUCT_NOT_FOUND", "المنتج غير متاح"));
        int available = inventoryRepository.findByProductId(product.getId())
                .map(i -> (int) i.available()).orElse(0);
        Cart cart = getOrCreate(userId);
        CartItem item = cartItemRepository.findByCartIdAndProductId(cart.getId(), product.getId())
                .orElseGet(() -> {
                    CartItem ci = new CartItem();
                    ci.setCartId(cart.getId());
                    ci.setProductId(product.getId());
                    ci.setQuantity(0);
                    return ci;
                });
        long newQty = item.getQuantity() + request.quantity();
        if (newQty > available) {
            throw ApiException.conflict("INVENTORY_INSUFFICIENT", "الكمية المتاحة من المنتج: " + available);
        }
        item.setQuantity(newQty);
        cartItemRepository.save(item);
        return view(userId);
    }

    @Transactional
    public CartView update(UUID userId, UUID itemId, UpdateCartItemRequest request) {
        Cart cart = getOrCreate(userId);
        CartItem item = cartItemRepository.findByIdAndCartId(itemId, cart.getId())
                .orElseThrow(() -> ApiException.notOwner());
        int available = inventoryRepository.findByProductId(item.getProductId())
                .map(i -> (int) i.available()).orElse(0);
        if (request.quantity() > available) {
            throw ApiException.conflict("INVENTORY_INSUFFICIENT", "الكمية المتاحة من المنتج: " + available);
        }
        item.setQuantity(request.quantity());
        cartItemRepository.save(item);
        return view(userId);
    }

    @Transactional
    public CartView remove(UUID userId, UUID itemId) {
        Cart cart = getOrCreate(userId);
        CartItem item = cartItemRepository.findByIdAndCartId(itemId, cart.getId())
                .orElseThrow(() -> ApiException.notOwner());
        cartItemRepository.delete(item);
        return view(userId);
    }
}
