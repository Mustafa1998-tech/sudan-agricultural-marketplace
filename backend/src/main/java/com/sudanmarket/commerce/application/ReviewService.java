package com.sudanmarket.commerce.application;

import com.sudanmarket.commerce.api.CommerceDtos.ReviewRequest;
import com.sudanmarket.commerce.api.CommerceDtos.ReviewView;
import com.sudanmarket.commerce.domain.OrderItemRepository;
import com.sudanmarket.commerce.domain.OrderStatus;
import com.sudanmarket.commerce.domain.Review;
import com.sudanmarket.commerce.domain.ReviewRepository;
import com.sudanmarket.catalog.domain.ProductRepository;
import com.sudanmarket.shared.api.PageResponse;
import com.sudanmarket.shared.audit.AuditService;
import com.sudanmarket.shared.error.ApiException;
import lombok.RequiredArgsConstructor;
import org.springframework.data.domain.PageRequest;
import org.springframework.data.domain.Sort;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.util.List;
import java.util.UUID;

@Service
@RequiredArgsConstructor
public class ReviewService {

    private final ReviewRepository reviewRepository;
    private final OrderItemRepository orderItemRepository;
    private final ProductRepository productRepository;
    private final AuditService auditService;
    private final CommerceMapper mapper;

    @Transactional
    public ReviewView add(UUID buyerId, ReviewRequest request) {
        productRepository.findById(request.productId())
                .orElseThrow(() -> ApiException.notFound("PRODUCT_NOT_FOUND", "المنتج غير موجود"));
        List<UUID> purchased = orderItemRepository.findPurchasedProductIds(buyerId, OrderStatus.COMPLETED);
        if (!purchased.contains(request.productId())) {
            throw new ApiException("REVIEW_NOT_ELIGIBLE", HttpStatus.FORBIDDEN,
                    "يمكن التقييم بعد استلام المنتج فقط");
        }
        if (reviewRepository.existsByProductIdAndBuyerId(request.productId(), buyerId)) {
            throw ApiException.conflict("REVIEW_ALREADY_EXISTS", "لقد قيمت هذا المنتج مسبقاً");
        }
        Review review = new Review();
        review.setProductId(request.productId());
        review.setBuyerId(buyerId);
        review.setRating(request.rating());
        review.setComment(request.comment());
        reviewRepository.save(review);
        auditService.record(buyerId, "REVIEW_CREATED", "Review", review.getId(), "rating=" + request.rating());
        return mapper.toReviewView(review);
    }

    public PageResponse<ReviewView> productReviews(UUID productId, int page, int size) {
        return PageResponse.from(reviewRepository.findByProductIdOrderByCreatedAtDesc(productId,
                PageRequest.of(page, Math.min(size, 50), Sort.by(Sort.Direction.DESC, "createdAt"))),
                mapper::toReviewView);
    }
}
