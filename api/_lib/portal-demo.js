// Synthetic enquiries for building the owner portal on Preview. Invented names, addresses and files; no customer data.
const day = (d) => new Date(Date.UTC(2026, 11, d, 14, 5)).toISOString();
export const DEMO = [
  { ref: 'RD-261201-DEMO1', status: 'notified', receivedAt: day(1), customer_type: 'builder', lang: 'en-CA',
    contact: { name: 'Sample Builder Ltd.', email: 'estimates@example.com', phone: '+1 416 555 0101', company: 'Sample Builder Ltd.' },
    project: { location: 'Example Street, Toronto', timeline: '1-3 months', type: 'Townhouses' }, services: ['drywall', 'taping'],
    files: [{ index: 1, name: 'A-101 floor plans.pdf', size: 18874368, ext: 'pdf', status: 'uploaded', scan: 'clean' },
            { index: 2, name: 'Elevations.dwg', size: 6291456, ext: 'dwg', status: 'uploaded', scan: 'pending' }] },
  { ref: 'RD-261205-DEMO2', status: 'notify_pending', receivedAt: day(5), customer_type: 'homeowner', lang: 'pt-BR',
    contact: { name: 'Cliente Exemplo', email: 'cliente@example.com', phone: '+1 647 555 0102' },
    project: { location: 'Sample Ave, Vaughan', timeline: 'ASAP' }, services: ['insulation'],
    files: [{ index: 1, name: 'basement.jpg', size: 3145728, ext: 'jpg', status: 'uploaded', scan: 'clean' },
            { index: 2, name: 'walkthrough.mov', size: 157286400, ext: 'mov', status: 'infected', scan: 'threats-found' }] },
  { ref: 'RD-261211-DEMO3', status: 'notified', receivedAt: day(11), customer_type: 'homeowner', lang: 'fr-CA',
    contact: { name: 'Client Fictif', email: 'client@example.com', phone: '+1 905 555 0103' },
    project: { location: 'Test Road, Mississauga', timeline: '3-6 months' }, services: ['popcorn-ceiling-removal'],
    files: [{ index: 1, name: 'quote.docx', size: 524288, ext: 'docx', status: 'rejected', scan: 'clean', reason: 'not-docx' },
            { index: 2, name: 'ceiling.heic', size: 4194304, ext: 'heic', status: 'scan-failed', scan: 'unsupported' }] },
];
// Downloads are offered only for files that finished all checks.
export const downloadable = (f) => f.status === 'uploaded' && f.scan === 'clean';
