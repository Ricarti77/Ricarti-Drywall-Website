# Privacy Policy page (/privacy), translated by i18n.py into /pt/privacidade, /es/privacidad, /fr/confidentialite, /it/privacy.
# Reflects the site as it is today: email-based enquiry handling (no database), customer file uploads switched off,
# no cookies, no analytics. LEGAL_NAME and EFFECTIVE are filled in once the owner confirms them.
import html
import build, pages

LEGAL_NAME = '17252790 Canada Inc'          # e.g. 'Ricarti Drywall Inc.' once confirmed -> "<legal name>, operating as Ricarti Drywall"
EFFECTIVE = ''           # set to the launch date, e.g. 'December 9, 2026'

CSS = '''
.rd-pp{padding:clamp(48px,7vw,96px) 0 clamp(64px,8vw,110px)}
.rd-pp .rd-wrap{max-width:820px}
.rd-pp .rd-eyebrow{display:block;font-size:12px;font-weight:600;letter-spacing:.22em;text-transform:uppercase;color:var(--bronze,#A8865A);margin:0 0 16px}
.rd-pp h1{font-family:var(--serif,Georgia,serif);font-weight:300;font-size:clamp(38px,5.4vw,64px);line-height:1.06;margin:0 0 14px}
.rd-pp .rd-pp-date{color:var(--muted,#6B665E);font-size:14px;margin:0 0 34px}
.rd-pp h2{font-family:var(--serif,Georgia,serif);font-weight:400;font-size:clamp(22px,2.6vw,28px);margin:46px 0 12px;padding-top:22px;border-top:1px solid var(--line,#D8D1C5)}
.rd-pp p,.rd-pp li{font-size:16.5px;line-height:1.7}
.rd-pp ul{padding-left:20px;margin:0 0 16px}
.rd-pp li{margin:0 0 6px}
.rd-pp a{color:inherit;text-decoration-color:var(--bronze,#A8865A);text-underline-offset:3px}
.rd-pp table{width:100%;border-collapse:collapse;margin:10px 0 18px;font-size:15px}
.rd-pp th,.rd-pp td{text-align:left;vertical-align:top;padding:12px 12px 12px 0;border-bottom:1px solid var(--line,#D8D1C5)}
.rd-pp th{font-size:12px;letter-spacing:.12em;text-transform:uppercase;color:var(--muted,#6B665E);font-weight:600}
.rd-pp .rd-pp-note{font-size:14px;color:var(--muted,#6B665E);margin-top:40px}
@media (max-width:640px){.rd-pp table,.rd-pp thead,.rd-pp tbody,.rd-pp tr,.rd-pp th,.rd-pp td{display:block}.rd-pp thead{display:none}.rd-pp td{border:0;padding:2px 0}.rd-pp tr{border-bottom:1px solid var(--line,#D8D1C5);padding:12px 0}.rd-pp td:first-child{font-weight:600}}
'''

def p(t): return '<p>%s</p>' % t
def ul(items): return '<ul>' + ''.join('<li>%s</li>' % i for i in items) + '</ul>'
def h2(t): return '<h2>%s</h2>' % t

def main():
    who = ('%s, operating as Ricarti Drywall,' % html.escape(LEGAL_NAME)) if LEGAL_NAME else 'Ricarti Drywall'
    eff = ('Effective %s' % EFFECTIVE) if EFFECTIVE else 'Effective on the launch of this website.'
    mail = '<a href="mailto:cris@ricartidrywall.ca">cris@ricartidrywall.ca</a>'
    rows = [
        ('Vercel', 'Hosts our website and runs the secure server function that receives your estimate request.', 'United States'),
        ('Resend', 'Delivers your enquiry to our business inbox and sends your confirmation email.', 'United States'),
        ('Cloudflare (Turnstile)', 'Security check on the estimate form that helps stop spam and automated submissions.', 'United States and other countries'),
        ('Microsoft 365', 'Our business email, where your enquiry and our correspondence with you are kept.', 'Microsoft data centres; may be outside Canada'),
    ]
    table = ('<table><thead><tr><th>Provider</th><th>What they do for us</th><th>Where</th></tr></thead><tbody>'
             + ''.join('<tr><td>%s</td><td>%s</td><td>%s</td></tr>' % r for r in rows) + '</tbody></table>')
    body = ''.join([
        '<main id="main" class="rd-pp"><div class="rd-wrap">',
        '<span class="rd-eyebrow">Privacy</span>',
        '<h1>Privacy Policy</h1>',
        '<p class="rd-pp-date">%s</p>' % eff,
        p('Ricarti Drywall respects your privacy. This policy explains what personal information we collect through ricartidrywall.ca and when you contact us, why we collect it, who helps us handle it, and the choices you have. We follow the principles of Canada’s Personal Information Protection and Electronic Documents Act (PIPEDA).'),
        h2('1. Who we are'),
        p('%s is a family-owned drywall, insulation, steel framing and architectural finishing company based in Toronto, Ontario, Canada.' % who),
        p('Our privacy contact is Cris Ricarti, Founder &amp; Owner. You can reach him at %s or (647) 482-1139.' % mail),
        h2('2. Information we collect'),
        p('When you request an estimate on our website, we collect what you enter in the form:'),
        ul(['Whether you are a homeowner or a builder or contractor.',
            'Your name and email address, and, if you choose, your phone number and company name.',
            'The project location, project type, timeline, the services you are interested in and your project description.',
            'Your preferred language.',
            'Whether you agreed to receive occasional project news by email. This box is optional and unticked by default.']),
        p('Your enquiry also includes a few details about how you found us: the page you sent it from, the first page you visited, the website that referred you and any campaign tags in the link you followed. Your browser keeps these only for the current visit and deletes them when you close the tab.'),
        p('The estimate form does not accept file uploads at this time. If you would like to share photos or drawings, you can email them to us after you receive your confirmation.'),
        p('When you email, call, text or message us, including on WhatsApp, Instagram, Facebook or LinkedIn, we receive the information you choose to share, including any photos, drawings or documents.'),
        p('To protect the form from spam and abuse, we briefly use your IP address to limit repeated submissions, and we use Cloudflare Turnstile, a security check that analyses browser and device signals to tell people from automated programs. We do not keep your IP address in our enquiry records.'),
        p('Our website does not use cookies, analytics or advertising trackers, and we never sell or rent your personal information.'),
        h2('3. How we use your information'),
        ul(['To reply to your enquiry, arrange a site visit and prepare your estimate.',
            'To communicate with you about your project, carry out the work and invoice it.',
            'To keep business, warranty, tax and accounting records.',
            'To protect our website and business from spam, fraud and misuse.',
            'To send occasional project news and seasonal tips by email, only if you opted in. We keep a record of your choice, every such email includes a way to unsubscribe, and you can withdraw your consent at any time.']),
        p('We use your information only for these purposes or as required by law.'),
        h2('4. How enquiries are stored'),
        p('Your estimate request is not stored in a separate database. Our website’s secure server function checks it and passes it to our email provider, which delivers it to our business inbox and sends you a confirmation. Your enquiry is then kept in our business email, together with our correspondence with you. Our email provider keeps a record of delivered messages for a limited period, and our hosting provider keeps short-lived technical logs that contain only a reference number and the result, not the content of your enquiry.'),
        h2('5. Service providers'),
        p('We share personal information only with companies that help us run our website and business, and only so they can provide their service to us:'),
        table,
        p('We may also share information when required by law, or with professional advisors such as our accountant, who must keep it confidential.'),
        p('Our pages link to Instagram, Facebook, LinkedIn, WhatsApp and Google Maps. If you follow these links, those companies’ own privacy policies apply.'),
        h2('6. Information processed outside Canada'),
        p('Some of our service providers process information in the United States or in other countries. While it is there, it may be accessible to the courts, law enforcement and national security authorities of those countries. By submitting the form, you understand that your information may be processed outside Canada for the purposes described in this policy.'),
        h2('7. How long we keep it'),
        ul(['Enquiries that do not lead to a project: up to 24 months, then deleted.',
            'Project records, such as correspondence, estimates, contracts and invoices: up to 7 years after the project ends, to meet warranty, tax and accounting requirements.',
            'Email delivery records held by our email provider: only for that provider’s limited retention period.']),
        h2('8. How we protect it'),
        p('Our website uses encrypted connections (HTTPS) throughout. Enquiries pass through our own secured server function, and our access keys are kept in encrypted settings, never in the website code. Only the owner and the people who need your enquiry to prepare your estimate can access it. No method of transmission or storage is completely secure, but we take reasonable steps to protect your information.'),
        h2('9. Your choices and rights'),
        p('You can ask us at any time to:'),
        ul(['Tell you what personal information we hold about you and how it has been used.',
            'Correct information that is wrong or incomplete.',
            'Delete your information, unless we must keep it by law or for an active project.',
            'Stop sending you project news.']),
        p('Email %s and we will reply within 30 days. If you are not satisfied with our answer, you can contact the Office of the Privacy Commissioner of Canada at <a href="https://www.priv.gc.ca" rel="noopener">priv.gc.ca</a>.' % mail),
        h2('10. Children'),
        p('Our services are for property owners, builders and contractors. We do not knowingly collect information from anyone under 18.'),
        h2('11. Changes to this policy'),
        p('We may update this policy when our website or services change. The current version is always on this page, with its effective date.'),
        h2('12. Contact us'),
        p('%s, operating as Ricarti Drywall<br>Toronto, Ontario, Canada<br>%s · (647) 482-1139' % (html.escape(LEGAL_NAME), mail)),
        '<p class="rd-pp-note">Translations of this policy are provided for convenience. If a translation differs from the English version, the English version applies.</p>',
        '</div></main>',
    ])
    build.write_page('/privacy', 'Privacy Policy | Ricarti Drywall',
                     'How Ricarti Drywall collects, uses and protects the personal information you share through our website and when you contact us.',
                     pages.shell('/privacy', body, ig=False), css=pages.HOME_CSS + CSS,
                     crumbs=[('Home', '/'), ('Privacy Policy', '/privacy')])

if __name__ == '__main__':
    main()
