package com.sudanmarket.catalog.domain;

import org.junit.jupiter.api.Test;

import static org.junit.jupiter.api.Assertions.assertEquals;

class InventoryTest {

    @Test
    void availableIsDerived() {
        Inventory inventory = new Inventory();
        inventory.setTotalQty(100);
        inventory.setReservedQty(30);
        inventory.setSoldQty(20);
        assertEquals(50, inventory.available());
    }

    @Test
    void availableNeverCountsReservedOrSold() {
        Inventory inventory = new Inventory();
        inventory.setTotalQty(1);
        inventory.setReservedQty(1);
        assertEquals(0, inventory.available());
        inventory.setSoldQty(1);
        inventory.setReservedQty(0);
        assertEquals(0, inventory.available());
    }
}
