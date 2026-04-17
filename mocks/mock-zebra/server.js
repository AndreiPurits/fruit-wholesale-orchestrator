'use strict';
const express = require('express');
const app = express();
app.use(express.json());

const PORT = 3003;
const jobs = new Map();

app.get('/health', (_, res) => res.json({ status: 'ok', service: 'mock-zebra' }));

// Queue a label print job
app.post('/api/print/labels', (req, res) => {
  const { template_id, data } = req.body;
  if (!template_id || !data) {
    return res.status(400).json({ error: 'template_id and data are required' });
  }
  const jobId = `ZBR-JOB-${Date.now()}`;
  const job = {
    job_id: jobId,
    template_id,
    barcode_value: data?.print_data?.barcode_value,
    product_name:  data?.print_data?.product_name,
    status: 'queued',
    queued_at: new Date().toISOString()
  };
  jobs.set(jobId, job);
  console.log(`[mock-zebra] Queued label job: ${jobId} | template: ${template_id} | item: ${job.product_name}`);
  res.status(201).json(job);
});

// Check job status
app.get('/api/print/labels/:jobId', (req, res) => {
  const job = jobs.get(req.params.jobId);
  if (!job) return res.status(404).json({ error: 'Job not found' });
  // Simulate: after 2s the job is "printed"
  const ageMs = Date.now() - new Date(job.queued_at).getTime();
  const status = ageMs > 2000 ? 'printed' : 'queued';
  res.json({ ...job, status });
});

// List all jobs (debugging)
app.get('/api/print/labels', (_, res) => {
  res.json({ jobs: Array.from(jobs.values()) });
});

app.listen(PORT, () => console.log(`[mock-zebra] Running on port ${PORT}`));
