package com.sudanmarket.commerce.application;

import com.sudanmarket.catalog.domain.Inventory;
import com.sudanmarket.catalog.domain.InventoryRepository;
import com.sudanmarket.catalog.domain.Product;
import com.sudanmarket.catalog.domain.ProductRepository;
import com.sudanmarket.catalog.domain.ProductStatus;
import com.sudanmarket.commerce.api.CommerceDtos.CheckoutRequest;
import com.sudanmarket.commerce.api.CommerceDtos.ParentOrderView;
import com.sudanmarket.commerce.domain.Cart;
import com.sudanmarket.commerce.domain.CartItem;
import com.sudanmarket.commerce.domain.CartItemRepository;
import com.sudanmarket.commerce.domain.CartRepository;
import com.sudanmarket.commerce.domain.InventoryReservation;
import com.sudanmarket.commerce.domain.InventoryReservationRepository;
import com.sudanmarket.commerce.domain.OrderItem;
import com.sudanmarket.commerce.domain.OrderItemRepository;
import com.sudanmarket.commerce.domain.OrderStatus;
import com.sudanmarket.commerce.domain.ParentOrder;
import com.sudanmarket.commerce.domain.ParentOrderRepository;
import com.sudanmarket.commerce.domain.Payment;
import com.sudanmarket.commerce.domain.PaymentRepository;
import com.sudanmarket.commerce.domain.SellerOrder;
import com.sudanmarket.commerce.domain.SellerOrderRepository;
import com.sudanmarket.sellers.domain.SellerProfile;
import com.sudanmarket.sellers.domain.SellerProfileRepository;
import com.sudanmarket.shared.audit.AuditService;
import com.sudanmarket.shared.error.ApiException;
import com.sudanmarket.shared.outbox.NotificationPayload;
import com.sudanmarket.shared.outbox.OutboxService;
import com.sudanmarket.shared.settings.PlatformSettingsService;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.time.Instant;
import java.time.temporal.ChronoUnit;
import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.Set;
import java.util.UUID;
import java.util.function.Function;
import java.util.stream.Collectors;

@Service
@RequiredArgsConstructor
public class CheckoutService {

    private static final Set<String> SUPPORTED_METHODS = Set.of("BANK_TRANSFER", "WALLET_TRANSFER");

    private final CartRepository cartRepository;
    private final CartItemRepository cartItemRepository;
    private final ProductRepository productRepository;
    private final InventoryRepository inventoryRepository;
    private final SellerProfileRepository sellerRepository;
    private final ParentOrderRepository parentOrderRepository;
    private final SellerOrderRepository sellerOrderRepository;
    private final OrderItemRepository orderItemRepository;
    private final InventoryReservationRepository reservationRepository;
    private final PaymentRepository paymentRepository;
    private final PlatformSettingsService settings;
    private final OutboxService outboxService;
    private final AuditService auditService;
    private final CommerceMapper mapper;

    @Transactional
    public ParentOrderView checkout(UUID buyerId, String idempotencyKey, CheckoutRequest request) {
        if (idempotencyKey == null || idempotencyKey.isBlank()) {
            throw ApiException.badRequest("VALIDATION_IDEMPOTENCY_KEY_REQUIRED", "ترويسة Idempotency-Key مطلوبة");
        }
        var existing = parentOrderRepository.findByBuyerIdAndIdempotencyKey(buyerId, idempotencyKey);
        if (existing.isPresent()) {
            return mapper.toParentView(existing.get(), true);
        }
        if (!SUPPORTED_METHODS.contains(request.paymentMethod())) {
            throw ApiException.badRequest("PAYMENT_METHOD_UNSUPPORTED",
                    "طريقة الدفع غير مدعومة حالياً (BANK_TRANSFER أو WALLET_TRANSFER)");
        }
        Cart cart = cartRepository.findByUserId(buyerId)
                .orElseThrow(() -> ApiException.badRequest("CART_EMPTY", "السلة فارغة"));
        List<CartItem> items = cartItemRepository.findByCartIdOrderByCreatedAtAsc(cart.getId());
        if (items.isEmpty()) {
            throw ApiException.badRequest("CART_EMPTY", "السلة فارغة");
        }
        Map<UUID, Product> products = productRepository.findAllById(
                        items.stream().map(CartItem::getProductId).toList()).stream()
                .collect(Collectors.toMap(Product::getId, Function.identity()));
        for (CartItem item : items) {
            Product p = products.get(item.getProductId());
            if (p == null || p.getStatus() != ProductStatus.PUBLISHED) {
                throw ApiException.conflict("PRODUCT_NOT_AVAILABLE", "أحد المنتجات في السلة لم يعد متاحاً");
            }
        }
        List<UUID> productIds = items.stream().map(CartItem::getProductId).distinct().sorted().toList();
        Map<UUID, Inventory> inventories = inventoryRepository.lockAllByProductIds(productIds).stream()
                .collect(Collectors.toMap(Inventory::getProductId, Function.identity()));
        for (CartItem item : items) {
            Inventory inv = inventories.get(item.getProductId());
            Product p = products.get(item.getProductId());
            if (inv == null || inv.available() < item.getQuantity()) {
                throw ApiException.conflict("INVENTORY_INSUFFICIENT",
                        "الكمية المتاحة غير كافية للمنتج: " + p.getName());
            }
        }

        int commissionBps = settings.getInt("commission_bps", 500);
        int ttlMinutes = settings.getInt("reservation_ttl_minutes", 60);
        Instant expiresAt = Instant.now().plus(ttlMinutes, ChronoUnit.MINUTES);

        Map<UUID, List<CartItem>> bySeller = new LinkedHashMap<>();
        for (CartItem item : items) {
            bySeller.computeIfAbsent(products.get(item.getProductId()).getSellerId(), k -> new ArrayList<>()).add(item);
        }

        long total = 0;
        long commissionTotal = 0;
        for (Map.Entry<UUID, List<CartItem>> entry : bySeller.entrySet()) {
            long subtotal = 0;
            for (CartItem item : entry.getValue()) {
                subtotal += products.get(item.getProductId()).getPriceMinor() * item.getQuantity();
            }
            total += subtotal;
            commissionTotal += Math.round(subtotal * commissionBps / 10000.0);
        }

        ParentOrder parent = new ParentOrder();
        parent.setBuyerId(buyerId);
        parent.setStatus(OrderStatus.PENDING);
        parent.setPaymentMethod(request.paymentMethod());
        parent.setBuyerName(request.buyerName().trim());
        parent.setBuyerPhone(request.buyerPhone());
        parent.setDeliveryCity(request.deliveryCity().trim());
        parent.setDeliveryAddress(request.deliveryAddress().trim());
        parent.setNotes(request.notes());
        parent.setIdempotencyKey(idempotencyKey);
        parent.setTotalMinor(total);
        parent.setCommissionTotalMinor(commissionTotal);
        parent.setShippingTotalMinor(0);
        parentOrderRepository.save(parent);

        for (Map.Entry<UUID, List<CartItem>> entry : bySeller.entrySet()) {
            UUID sellerId = entry.getKey();
            List<CartItem> sellerItems = entry.getValue();
            long subtotal = 0;
            for (CartItem item : sellerItems) {
                subtotal += products.get(item.getProductId()).getPriceMinor() * item.getQuantity();
            }
            long commission = Math.round(subtotal * commissionBps / 10000.0);

            SellerOrder sellerOrder = new SellerOrder();
            sellerOrder.setParentOrderId(parent.getId());
            sellerOrder.setSellerId(sellerId);
            sellerOrder.setStoreId(products.get(sellerItems.getFirst().getProductId()).getStoreId());
            sellerOrder.setStatus(OrderStatus.PENDING);
            sellerOrder.setSubtotalMinor(subtotal);
            sellerOrder.setCommissionMinor(commission);
            sellerOrder.setCommissionRateBps(commissionBps);
            sellerOrder.setShippingMinor(0);
            sellerOrderRepository.save(sellerOrder);

            for (CartItem item : sellerItems) {
                Product product = products.get(item.getProductId());
                OrderItem orderItem = new OrderItem();
                orderItem.setSellerOrderId(sellerOrder.getId());
                orderItem.setProductId(product.getId());
                orderItem.setProductName(product.getName());
                orderItem.setUnit(product.getUnit().name());
                orderItem.setUnitPriceMinor(product.getPriceMinor());
                orderItem.setQuantity(item.getQuantity());
                orderItem.setLineTotalMinor(product.getPriceMinor() * item.getQuantity());
                orderItemRepository.save(orderItem);

                Inventory inventory = inventories.get(product.getId());
                inventory.setReservedQty(inventory.getReservedQty() + item.getQuantity());

                InventoryReservation reservation = new InventoryReservation();
                reservation.setSellerOrderId(sellerOrder.getId());
                reservation.setOrderItemId(orderItem.getId());
                reservation.setProductId(product.getId());
                reservation.setQuantity(item.getQuantity());
                reservation.setExpiresAt(expiresAt);
                reservationRepository.save(reservation);
            }
            notifySeller(sellerId, "طلب جديد", "لديك طلب جديد رقم " + sellerOrder.getId(), parent.getId());
        }
        inventoryRepository.saveAll(inventories.values());

        Payment payment = new Payment();
        payment.setParentOrderId(parent.getId());
        payment.setAttemptNo(1);
        payment.setStatus(com.sudanmarket.commerce.domain.PaymentStatus.INITIATED);
        payment.setMethod(request.paymentMethod());
        payment.setAmountMinor(total);
        paymentRepository.save(payment);

        cartItemRepository.deleteAll(items);

        outboxService.enqueue("USER", buyerId, "ORDER_CREATED", new NotificationPayload(buyerId, "ORDER_CREATED",
                "تم استلام طلبك", "طلبك رقم " + parent.getId() + " قيد المراجعة من البائعين", "PARENT_ORDER", parent.getId()));
        auditService.record(buyerId, "ORDER_CREATED", "ParentOrder", parent.getId(),
                "sellers=" + bySeller.size() + ", totalMinor=" + total);
        return mapper.toParentView(parent, true);
    }

    private void notifySeller(UUID sellerId, String title, String body, UUID parentOrderId) {
        sellerRepository.findById(sellerId).map(SellerProfile::getUserId).ifPresent(userId ->
                outboxService.enqueue("USER", userId, "SELLER_ORDER_CREATED", new NotificationPayload(userId,
                        "SELLER_ORDER_CREATED", title, body, "PARENT_ORDER", parentOrderId)));
    }
}
