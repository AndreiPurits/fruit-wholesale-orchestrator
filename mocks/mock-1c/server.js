'use strict';
const express = require('express');
const app = express();
app.use(express.json());

const PORT = 3001;
const store = new Map(); // in-memory order store

// Health check
app.get('/health', (_, res) => res.json({ status: 'ok', service: 'mock-1c' }));

// Create order
app.post('/api/1c/orders', (req, res) => {
  const idempotencyKey = req.headers['x-idempotency-key'] || '';
  const orderId = `1C-ORD-${Date.now()}`;
  const record = {
    id: orderId,
    order_id: req.body.order_id,
    status: 'created',
    idempotency_key: idempotencyKey,
    created_at: new Date().toISOString()
  };
  store.set(idempotencyKey || orderId, record);
  console.log(`[mock-1c] Created order: ${orderId}`);
  res.status(201).json(record);
});

// Attach documents to order
app.post('/api/1c/orders/:id/documents', (req, res) => {
  const { id } = req.params;
  console.log(`[mock-1c] Attached docs to order: ${id}`);
  res.json({ id, documents_attached: true, count: (req.body.edi_documents || []).length });
});

// Create UPD
app.post('/api/1c/orders/:id/upd', (req, res) => {
  const { id } = req.params;
  const idempotencyKey = req.headers['x-idempotency-key'] || '';
  const updId = `1C-UPD-${new Date().toISOString().slice(0,10).replace(/-/g,'')}-${id.slice(-4)}`;
  const invoiceIds = [`INV-${id}-001`, `INV-${id}-002`];
  console.log(`[mock-1c] Created UPD: ${updId} for order: ${id}`);
  res.status(201).json({
    upd_id: updId,
    invoice_ids: invoiceIds,
    status: 'created',
    idempotency_key: idempotencyKey,
    pdf_url: `http://mock-1c:3001/api/1c/docs/${updId}.pdf`
  });
});

// Get transport data
app.get('/api/1c/orders/:id/transport', (req, res) => {
  const { id } = req.params;
  res.json({
    order_id: id,
    vehicle_number: 'А000АА777',
    departure_address: 'Москва, Склад №1, ул. Складская, д.1',
    arrival_address: 'Тула, METRO РЦ, ул. Логистическая, д.5',
    scheduled_departure: new Date(Date.now() + 86400000).toISOString()
  });
});

app.listen(PORT, () => console.log(`[mock-1c] Running on port ${PORT}`));
