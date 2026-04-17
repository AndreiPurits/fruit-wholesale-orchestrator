'use strict';
/**
 * S3-compatible storage helper.
 * Uses fetch (Node 18+) with AWS Signature V4 — or MinIO pre-signed URLs.
 * In n8n workflows, use HTTP Request nodes directly with S3_ENDPOINT env var.
 * This module is for use in scripts and mock services.
 */

const S3_ENDPOINT = process.env.S3_ENDPOINT || 'http://minio:9000';
const S3_BUCKET   = process.env.S3_BUCKET   || 'fruit-wholesale';
const ACCESS_KEY  = process.env.S3_ACCESS_KEY;
const SECRET_KEY  = process.env.S3_SECRET_KEY;

/**
 * Build an S3 object path for a given entity type
 */
const paths = {
  orderDoc:   (caseId, filename)     => `cases/${caseId}/orders/${filename}`,
  productDoc: (caseId, docId, filename) => `cases/${caseId || 'standalone'}/docs/${docId}/${filename}`,
  entities:   (docId)                => `cases/standalone/docs/${docId}/entities.json`,
  label:      (docId)                => `labels/${docId}/label.zpl`,
  bundle:     (caseId)               => `cases/${caseId}/bundles/shipment_bundle.json`
};

/**
 * Full S3 URL for a given path
 */
function objectUrl(key) {
  return `${S3_ENDPOINT}/${S3_BUCKET}/${key}`;
}

module.exports = { paths, objectUrl, S3_ENDPOINT, S3_BUCKET };
