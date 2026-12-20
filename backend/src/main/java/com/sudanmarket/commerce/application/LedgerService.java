package com.sudanmarket.commerce.application;

import com.sudanmarket.commerce.api.CommerceDtos.AccountBalance;
import com.sudanmarket.commerce.api.CommerceDtos.LedgerEntryView;
import com.sudanmarket.commerce.api.CommerceDtos.LedgerSummaryView;
import com.sudanmarket.commerce.domain.LedgerEntry;
import com.sudanmarket.commerce.domain.LedgerEntryRepository;
import com.sudanmarket.shared.api.PageResponse;
import lombok.RequiredArgsConstructor;
import org.springframework.data.domain.PageRequest;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.util.ArrayList;
import java.util.List;
import java.util.UUID;

@Service
@RequiredArgsConstructor
public class LedgerService {

    private final LedgerEntryRepository ledgerRepository;
    private final CommerceMapper mapper;

    public record Line(String accountCode, long debitMinor, long creditMinor) {
        public static Line debit(String accountCode, long amount) {
            return new Line(accountCode, amount, 0);
        }

        public static Line credit(String accountCode, long amount) {
            return new Line(accountCode, 0, amount);
        }
    }

    /**
     * Posts a balanced double-entry journal. Rows are append-only; corrections must be
     * posted as reversal entries with the same invariant.
     */
    @Transactional
    public UUID post(String referenceType, UUID referenceId, UUID parentOrderId, UUID sellerId,
                     String description, List<Line> lines, String keyPrefix) {
        long debits = lines.stream().mapToLong(Line::debitMinor).sum();
        long credits = lines.stream().mapToLong(Line::creditMinor).sum();
        if (debits != credits) {
            throw new IllegalStateException("Unbalanced journal: debits=" + debits + " credits=" + credits);
        }
        if (debits <= 0) {
            throw new IllegalStateException("Empty journal");
        }
        UUID journalId = UUID.randomUUID();
        List<LedgerEntry> entries = new ArrayList<>();
        for (Line line : lines) {
            if (line.debitMinor() == 0 && line.creditMinor() == 0) {
                continue;
            }
            LedgerEntry entry = new LedgerEntry();
            entry.setJournalId(journalId);
            entry.setAccountCode(line.accountCode());
            entry.setDebitMinor(line.debitMinor());
            entry.setCreditMinor(line.creditMinor());
            entry.setReferenceType(referenceType);
            entry.setReferenceId(referenceId);
            entry.setParentOrderId(parentOrderId);
            entry.setSellerId(sellerId);
            entry.setDescription(description);
            entry.setIdempotencyKey(keyPrefix + "-" + line.accountCode());
            entries.add(entry);
        }
        ledgerRepository.saveAll(entries);
        return journalId;
    }

    public PageResponse<LedgerEntryView> entries(int page, int size) {
        return PageResponse.from(ledgerRepository.findAllByOrderByCreatedAtDesc(
                PageRequest.of(page, Math.min(size, 100))), mapper::toLedgerView);
    }

    public LedgerSummaryView summary() {
        List<AccountBalance> accounts = ledgerRepository.summaryByAccount().stream()
                .map(row -> {
                    long debit = ((Number) row[1]).longValue();
                    long credit = ((Number) row[2]).longValue();
                    return new AccountBalance((String) row[0], debit, credit, debit - credit);
                }).toList();
        long debits = ledgerRepository.totalDebits();
        long credits = ledgerRepository.totalCredits();
        return new LedgerSummaryView(debits, credits, debits == credits, accounts);
    }
}
