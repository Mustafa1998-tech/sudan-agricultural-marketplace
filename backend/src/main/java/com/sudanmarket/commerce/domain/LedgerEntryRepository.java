package com.sudanmarket.commerce.domain;

import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

import java.util.List;
import java.util.UUID;

public interface LedgerEntryRepository extends JpaRepository<LedgerEntry, UUID> {

    List<LedgerEntry> findByJournalId(UUID journalId);

    Page<LedgerEntry> findAllByOrderByCreatedAtDesc(Pageable pageable);

    @Query("select coalesce(sum(l.creditMinor - l.debitMinor), 0) from LedgerEntry l where l.accountCode = :accountCode")
    long balanceForAccount(@Param("accountCode") String accountCode);

    @Query("select coalesce(sum(l.debitMinor), 0) from LedgerEntry l")
    long totalDebits();

    @Query("select coalesce(sum(l.creditMinor), 0) from LedgerEntry l")
    long totalCredits();

    @Query("select l.accountCode, sum(l.debitMinor), sum(l.creditMinor) from LedgerEntry l group by l.accountCode order by l.accountCode")
    List<Object[]> summaryByAccount();
}
