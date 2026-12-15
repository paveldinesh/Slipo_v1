import { z } from 'zod';

export const BillTypeSchema = z.enum([
  'restaurant',
  'shop',
  'gst_invoice',
  'fuel',
  'online_order',
  'upi',
  'warranty',
  'other',
]);

export const ScanReceiptItemSchema = z.object({
  name: z.string(),
  quantity: z.number().default(1),
  rate: z.number().nullable(),
  amount: z.number().nullable(),
});

export const ScanReceiptInputSchema = z.object({
  imageBase64: z.string().describe('Base64 encoded JPEG of receipt, max 1600px long side and 500KB'),
});

export const ScanReceiptOutputSchema = z.object({
  bill_type: BillTypeSchema,
  merchant: z.string().nullable(),
  bill_no: z.string().nullable(),
  date: z.string().nullable().describe('YYYY-MM-DD or null'),
  items: z.array(ScanReceiptItemSchema),
  tax: z.number().nullable().describe('Sum of printed GST/CGST/SGST/VAT, or null'),
  round_off: z.number().nullable(),
  total_amount: z.number().nullable().describe('Printed Net/Grand/Total, never computed'),
  amount_in_words: z.string().nullable(),
  items_printed_count: z.number().nullable().describe('From Items / Qty if printed, else null'),
  warranty_months: z.number().nullable().describe('Warranty only'),
});

export type ScanReceiptInput = z.infer<typeof ScanReceiptInputSchema>;
export type ScanReceiptOutput = z.infer<typeof ScanReceiptOutputSchema>;
