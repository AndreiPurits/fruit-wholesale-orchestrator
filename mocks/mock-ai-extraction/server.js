'use strict';
const express = require('express');
const multer  = require('multer');
const path    = require('path');
const fs      = require('fs');

const app    = express();
const upload = multer({ storage: multer.memoryStorage() });
const PORT   = 3002;

app.get('/health', (_, res) => res.json({ status: 'ok', service: 'mock-ai-extraction' }));

app.post('/api/ai/extract', upload.single('file'), (req, res) => {
  const docType = req.body.doc_type || 'generic';
  const fixturePath = path.join(__dirname, 'fixtures', `${docType}.json`);

  let fixture;
  if (fs.existsSync(fixturePath)) {
    fixture = JSON.parse(fs.readFileSync(fixturePath, 'utf8'));
  } else {
    // Generic fallback
    fixture = JSON.parse(fs.readFileSync(path.join(__dirname, 'fixtures', 'generic.json'), 'utf8'));
  }

  // Randomise doc_number suffix for variety
  const suffix = Math.floor(Math.random() * 90000) + 10000;
  const today  = new Date();
  const expiry = new Date(today);
  expiry.setDate(expiry.getDate() + 45);

  const response = {
    ...fixture,
    doc_number:       `${fixture.doc_number_prefix || 'ФС-77'}-${today.getFullYear()}-${suffix}`,
    declaration_date: today.toISOString().slice(0, 10),
    expiry_date:      expiry.toISOString().slice(0, 10),
    extracted_at:     today.toISOString()
  };

  console.log(`[mock-ai] Extracted entities for doc_type=${docType}, confidence=${response.confidence_score}`);
  res.json(response);
});

app.listen(PORT, () => console.log(`[mock-ai-extraction] Running on port ${PORT}`));
