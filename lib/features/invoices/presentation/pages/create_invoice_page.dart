import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:uuid/uuid.dart';

import '../../../../app/providers.dart';
import '../../../../app/router.dart';
import '../../../../l10n/loc.dart';
import '../../../../shared/design_system/app_colors.dart';
import '../../../../shared/format/money.dart';
import '../../../../shared/widgets/wave_background/wave_background.dart';
import '../../../products/application/products_controller.dart';
import '../../../products/domain/product.dart';
import '../../../settings/application/settings_controller.dart';
import '../../../settings/data/organization_repository.dart';
import '../../application/document_template_controller.dart';
import '../../application/invoices_controller.dart';
import '../../data/exchange_rate_service.dart';
import '../../data/invoice_providers.dart';
import '../../domain/invoice.dart';
import '../widgets/invoice_a4_preview_card.dart';
import '../widgets/invoice_branding_sheet.dart';

class CreateInvoicePage extends ConsumerStatefulWidget {
  const CreateInvoicePage({super.key});

  @override
  ConsumerState<CreateInvoicePage> createState() => _CreateInvoicePageState();
}

class _CreateInvoicePageState extends ConsumerState<CreateInvoicePage> {
  static const List<String> _documentTitles = [
    'TAX INVOICE',
    'INVOICE',
    'PROFORMA INVOICE',
    'QUOTATION',
  ];

  static const List<(String, int?)> _paymentTermPresets = [
    ('Due on Receipt', 0),
    ('Net 7', 7),
    ('Net 14', 14),
    ('Net 30', 30),
  ];

  static const List<String> _unitsOfMeasure = [
    'Pcs',
    'Service',
    'Hours',
    'Days',
    'Bags',
    'Kg',
    'Boxes',
    'Trips',
    'Meters',
    'Lot',
  ];

  static const List<String> _paymentMethods = [
    'Bank Transfer',
    'Mobile Money',
    'Cash',
    'Cheque',
    'Card',
  ];

  String _documentTitle = 'INVOICE';
  String _paymentTerms = 'Net 14';
  String _baseCurrency = 'TZS';
  String _currency = 'TZS';
  double _exchangeRate = 1.0;
  String _rateSource = 'identity';
  bool _loadingRate = false;
  final _exchangeRateController = TextEditingController(text: '1');
  final Map<String, Map<String, double>> _currencyPriceCache = {};
  final List<String> _customCurrencies = [];
  DateTime _issueDate = DateTime.now();
  DateTime? _dueDate = DateTime.now().add(const Duration(days: 14));

  final _issueDateController = TextEditingController();
  final _dueDateController = TextEditingController();
  final _referenceController = TextEditingController();

  String? _customerId;
  final _customerNameController = TextEditingController();
  final _customerAttentionController = TextEditingController();
  final _customerTinController = TextEditingController();
  final _customerVrnController = TextEditingController();
  final _customerPhoneController = TextEditingController();
  final _customerEmailController = TextEditingController();
  final _customerAddressController = TextEditingController();

  final _lines = <_LineInputs>[_LineInputs()];
  final _invoiceDiscountController = TextEditingController();
  double? _baseInvoiceDiscount;

  bool _hasInitialDeposit = false;
  final List<_InitialPaymentEntry> _initialPaymentEntries = [];

  final _paymentInstructionsController = TextEditingController();
  final _notesController = TextEditingController();
  final _signatoryNameController = TextEditingController();
  final _signatoryTitleController = TextEditingController();
  bool _prefilledFromOrg = false;

  bool _saving = false;
  final String _invoiceId = const Uuid().v4();
  String? _error;

  @override
  void initState() {
    super.initState();
    if (_initialPaymentEntries.isEmpty) {
      _initialPaymentEntries.add(_InitialPaymentEntry());
    }
    _issueDateController.text = _isoDate(_issueDate);
    _dueDateController.text = _isoDate(_dueDate!);
    Future.microtask(() {
      ref.read(customersControllerProvider.notifier).load();
      ref.read(productsControllerProvider.notifier).load();
      ref.read(settingsControllerProvider.notifier).load();
      ref.read(documentTemplateControllerProvider.notifier).ensureLoaded();
      ref.read(exchangeRateServiceProvider).refreshRates(_baseCurrency);
    });
  }

  @override
  void dispose() {
    _exchangeRateController.dispose();
    _issueDateController.dispose();
    _dueDateController.dispose();
    _referenceController.dispose();
    _customerNameController.dispose();
    _customerAttentionController.dispose();
    _customerTinController.dispose();
    _customerVrnController.dispose();
    _customerPhoneController.dispose();
    _customerEmailController.dispose();
    _customerAddressController.dispose();
    _invoiceDiscountController.dispose();
    for (final entry in _initialPaymentEntries) {
      entry.dispose();
    }
    _paymentInstructionsController.dispose();
    _notesController.dispose();
    _signatoryNameController.dispose();
    _signatoryTitleController.dispose();
    for (final line in _lines) {
      line.dispose();
    }
    super.dispose();
  }

  void _syncDefaultsFromOrganization(Organization org) {
    if (_prefilledFromOrg) return;
    _prefilledFromOrg = true;

    final orgCurrency = CurrencyRegistry.normalizeCode(
      org.currency,
      fallback: 'TZS',
    );
    _baseCurrency = orgCurrency;
    _currency = orgCurrency;
    _exchangeRate = 1.0;
    _rateSource = 'identity';
    _exchangeRateController.text = '1';
    Future.microtask(() {
      if (mounted) {
        ref.read(exchangeRateServiceProvider).refreshRates(orgCurrency);
      }
    });

    if (org.isVatRegistered) {
      _documentTitle = 'TAX INVOICE';
      final vatRate = org.defaultVatRate > 0 ? org.defaultVatRate : 18.0;
      for (final line in _lines) {
        if (line.taxRatePercent == 0) {
          line.taxRatePercent = vatRate;
        }
      }
    }

    final bankLines = <String>[];
    if (org.bankName != null && org.bankName!.trim().isNotEmpty) {
      bankLines.add('Bank: ${org.bankName!.trim()}');
    }
    if (org.bankAccountName != null && org.bankAccountName!.trim().isNotEmpty) {
      bankLines.add('Account Name: ${org.bankAccountName!.trim()}');
    }
    if (org.bankAccountNumber != null &&
        org.bankAccountNumber!.trim().isNotEmpty) {
      bankLines.add('Account No: ${org.bankAccountNumber!.trim()}');
    }
    if (org.bankBranchOrSwift != null &&
        org.bankBranchOrSwift!.trim().isNotEmpty) {
      bankLines.add('Branch / SWIFT: ${org.bankBranchOrSwift!.trim()}');
    }
    if (org.mobileMoneyDetails != null &&
        org.mobileMoneyDetails!.trim().isNotEmpty) {
      bankLines.add('Mobile Money: ${org.mobileMoneyDetails!.trim()}');
    }
    if (_paymentInstructionsController.text.isEmpty && bankLines.isNotEmpty) {
      _paymentInstructionsController.text = bankLines.join('\n');
    }
    if (_notesController.text.isEmpty &&
        org.invoiceTerms != null &&
        org.invoiceTerms!.trim().isNotEmpty) {
      _notesController.text = org.invoiceTerms!.trim();
    }
    if (_signatoryNameController.text.isEmpty &&
        org.authorizedSignatoryName != null &&
        org.authorizedSignatoryName!.trim().isNotEmpty) {
      _signatoryNameController.text = org.authorizedSignatoryName!.trim();
    }
    if (_signatoryTitleController.text.isEmpty &&
        org.authorizedSignatoryTitle != null &&
        org.authorizedSignatoryTitle!.trim().isNotEmpty) {
      _signatoryTitleController.text = org.authorizedSignatoryTitle!.trim();
    }
  }

  double get _subtotal => _lines.fold(0, (sum, line) => sum + line.lineTotal);

  double get _totalTax => _lines.fold(0, (sum, line) => sum + line.lineTax);

  double get _invoiceDiscount =>
      double.tryParse(_invoiceDiscountController.text.trim()) ?? 0;

  double get _totalAmount {
    final net = (_subtotal - _invoiceDiscount).clamp(0.0, double.infinity);
    return net + _totalTax;
  }

  double get _initialPaid => _hasInitialDeposit
      ? _initialPaymentEntries.fold<double>(0.0, (sum, e) => sum + e.amount)
      : 0;

  double get _balanceDue {
    final bal = _totalAmount - _initialPaid;
    return bal < 0 ? 0 : bal;
  }

  int _step = 0;

  bool get _canContinue {
    switch (_step) {
      case 0:
        return _customerNameController.text.trim().isNotEmpty;
      case 1:
        return _lines.any((line) => line.description.text.trim().isNotEmpty);
      default:
        return true;
    }
  }

  bool get _canSave =>
      !_saving &&
      _customerNameController.text.trim().isNotEmpty &&
      _lines.any((line) => line.description.text.trim().isNotEmpty);

  void _onSelectCustomer(
    String? id,
    List<Map<String, dynamic>> customerItems,
  ) {
    setState(() {
      _customerId = id;
      if (id == null) return;
      final found = customerItems.where((c) => c['id'] == id).firstOrNull;
      if (found != null) {
        _customerNameController.text =
            ((found['name'] as String?) ?? '').trim();
        _customerPhoneController.text =
            ((found['phone'] as String?) ?? '').trim();
        _customerEmailController.text =
            ((found['email'] as String?) ?? '').trim();
        _customerTinController.text =
            ((found['taxId'] as String?) ?? (found['tin'] as String?) ?? '')
                .trim();
        _customerAddressController.text =
            ((found['address'] as String?) ?? '').trim();
      }
    });
  }

  CustomerInvoice _buildDraftPreviewInvoice(Organization? org) {
    final activeLines = _lines
        .where((l) => l.description.text.trim().isNotEmpty)
        .toList(growable: false);
    final invoiceLines = List<InvoiceLine>.generate(activeLines.length, (i) {
      final line = activeLines[i];
      return InvoiceLine(
        id: 'draft-line-$i',
        productId: line.productId,
        sku: line.sku,
        description: line.description.text.trim(),
        unitOfMeasure: line.unitOfMeasure,
        quantity: line.parsedQuantity,
        unitPrice: line.parsedUnitPrice,
        discountAmount: line.parsedDiscount,
        taxRatePercent: line.taxRatePercent,
        lineTotal: line.lineTotal,
        taxAmount: line.lineTax,
      );
    });
    final status = _balanceDue <= 0 && _totalAmount > 0
        ? InvoiceStatus.paid
        : (_initialPaid > 0
            ? InvoiceStatus.partiallyPaid
            : InvoiceStatus.unpaid);

    final draftPayments = <CustomerInvoicePayment>[];
    if (_hasInitialDeposit) {
      var pIdx = 1;
      for (final entry in _initialPaymentEntries) {
        if (entry.amount > 0) {
          draftPayments.add(
            CustomerInvoicePayment(
              id: 'draft-pmt-$pIdx',
              amount: entry.amount,
              method: entry.method,
              reference: entry.reference,
              paidAtUtc: DateTime.now().toUtc(),
            ),
          );
          pIdx++;
        }
      }
    }

    return CustomerInvoice(
      id: _invoiceId,
      number: 'PREVIEW',
      documentTitle: _documentTitle,
      referenceNumber: _referenceController.text.trim().isEmpty
          ? null
          : _referenceController.text.trim(),
      paymentTerms: _paymentTerms,
      customerId: _customerId,
      customerName: _customerNameController.text.trim(),
      customerAttention: _customerAttentionController.text.trim().isEmpty
          ? null
          : _customerAttentionController.text.trim(),
      customerPhone: _customerPhoneController.text.trim().isEmpty
          ? null
          : _customerPhoneController.text.trim(),
      customerEmail: _customerEmailController.text.trim().isEmpty
          ? null
          : _customerEmailController.text.trim(),
      customerAddress: _customerAddressController.text.trim().isEmpty
          ? null
          : _customerAddressController.text.trim(),
      customerTin: _customerTinController.text.trim().isEmpty
          ? null
          : _customerTinController.text.trim(),
      customerVrn: _customerVrnController.text.trim().isEmpty
          ? null
          : _customerVrnController.text.trim(),
      currency: _currency,
      exchangeRate: _exchangeRate,
      baseCurrency: _baseCurrency,
      baseTotalAmount: _totalAmount * _exchangeRate,
      issueDate: _issueDate,
      dueDate: _dueDate,
      notes: _notesController.text.trim().isEmpty
          ? null
          : _notesController.text.trim(),
      paymentInstructions: _paymentInstructionsController.text.trim().isEmpty
          ? null
          : _paymentInstructionsController.text.trim(),
      authorizedSignatoryName: _signatoryNameController.text.trim().isEmpty
          ? null
          : _signatoryNameController.text.trim(),
      authorizedSignatoryTitle: _signatoryTitleController.text.trim().isEmpty
          ? null
          : _signatoryTitleController.text.trim(),
      status: status,
      subtotal: _subtotal,
      discountAmount: _invoiceDiscount,
      taxAmount: _totalTax,
      totalAmount: _totalAmount,
      amountPaid: _initialPaid,
      balanceDue: _balanceDue,
      paymentMethod: draftPayments.isNotEmpty
          ? draftPayments.map((p) => p.method).join(', ')
          : null,
      paymentReference: draftPayments.isNotEmpty
          ? draftPayments
              .map((p) => p.reference)
              .whereType<String>()
              .where((r) => r.isNotEmpty)
              .join(', ')
          : null,
      payments: draftPayments,
      lines: invoiceLines,
      isSynced: false,
    );
  }

  void _applyPaymentTermPreset(String term, int? days) {
    setState(() {
      _paymentTerms = term;
      if (days != null) {
        final nextDue = _issueDate.add(Duration(days: days));
        _dueDate = nextDue;
        _dueDateController.text = _isoDate(nextDue);
      }
    });
  }

  Future<Map<String, double>> _loadNativeCurrencyPrices(String currency) async {
    final normalized = CurrencyRegistry.normalizeCode(currency);
    final cached = _currencyPriceCache[normalized];
    if (cached != null) return cached;

    try {
      final repo = ref.read(productRepositoryProvider);
      final lists = await repo.priceLists();
      final matching = lists.where(
        (pl) => pl.currency.trim().toUpperCase() == normalized,
      );
      final map = <String, double>{};
      for (final pl in matching) {
        final rows = await repo.prices(pl.id);
        for (final row in rows) {
          if (row.price > 0) {
            map.putIfAbsent(row.productId, () => row.price);
          }
        }
      }
      _currencyPriceCache[normalized] = map;
      return map;
    } catch (_) {
      return const {};
    }
  }

  void _captureBaseAmountsBeforeRateChange() {
    for (final line in _lines) {
      if (line.baseUnitPrice == null && line.parsedUnitPrice > 0) {
        line.baseUnitPrice = line.parsedUnitPrice * _exchangeRate;
      }
      if (line.baseDiscount == null && line.parsedDiscount > 0) {
        line.baseDiscount = line.parsedDiscount * _exchangeRate;
      }
    }
    if (_baseInvoiceDiscount == null && _invoiceDiscount > 0) {
      _baseInvoiceDiscount = _invoiceDiscount * _exchangeRate;
    }
    for (final entry in _initialPaymentEntries) {
      if (entry.baseAmount == null && entry.amount > 0) {
        entry.baseAmount = entry.amount * _exchangeRate;
      }
    }
  }

  void _applyCurrencyAndRate(
    String targetCurrency,
    double nextRate,
    String source, {
    bool updateControllerText = true,
  }) {
    if (nextRate <= 0 || !nextRate.isFinite) return;
    final nativePrices = _currencyPriceCache[targetCurrency] ?? const {};

    setState(() {
      _currency = targetCurrency;
      _exchangeRate = targetCurrency == _baseCurrency ? 1.0 : nextRate;
      _rateSource = targetCurrency == _baseCurrency ? 'identity' : source;
      _loadingRate = false;
      if (updateControllerText) {
        _exchangeRateController.text =
            ExchangeRateService.formatRateDisplay(_exchangeRate);
      }

      for (final line in _lines) {
        final nativePrice =
            line.productId != null ? nativePrices[line.productId!] : null;
        if (nativePrice != null && nativePrice > 0) {
          line.unitPrice.text =
              CurrencyRegistry.formatInputValue(nativePrice, targetCurrency);
        } else if (line.baseUnitPrice != null && line.baseUnitPrice! > 0) {
          final converted = roundToCurrency(
            line.baseUnitPrice! / _exchangeRate,
            targetCurrency,
          );
          line.unitPrice.text =
              CurrencyRegistry.formatInputValue(converted, targetCurrency);
        }

        if (line.baseDiscount != null && line.baseDiscount! > 0) {
          final convertedDisc = roundToCurrency(
            line.baseDiscount! / _exchangeRate,
            targetCurrency,
          );
          line.discount.text =
              CurrencyRegistry.formatInputValue(convertedDisc, targetCurrency);
        }
      }

      if (_baseInvoiceDiscount != null && _baseInvoiceDiscount! > 0) {
        final convertedInvDisc = roundToCurrency(
          _baseInvoiceDiscount! / _exchangeRate,
          targetCurrency,
        );
        _invoiceDiscountController.text =
            CurrencyRegistry.formatInputValue(convertedInvDisc, targetCurrency);
      }

      for (final entry in _initialPaymentEntries) {
        if (entry.baseAmount != null && entry.baseAmount! > 0) {
          final convertedAmt = roundToCurrency(
            entry.baseAmount! / _exchangeRate,
            targetCurrency,
          );
          entry.amountController.text =
              CurrencyRegistry.formatInputValue(convertedAmt, targetCurrency);
        }
      }
    });
  }

  Future<void> _onCurrencySelected(
    String nextCurrency, {
    bool preferMarketRate = false,
  }) async {
    final normalized = CurrencyRegistry.normalizeCode(nextCurrency);
    _captureBaseAmountsBeforeRateChange();

    if (normalized == _baseCurrency) {
      await _loadNativeCurrencyPrices(normalized);
      if (!mounted) return;
      _applyCurrencyAndRate(normalized, 1.0, 'identity');
      return;
    }

    setState(() {
      _currency = normalized;
      _loadingRate = true;
    });

    final rateService = ref.read(exchangeRateServiceProvider);
    final results = await Future.wait([
      rateService.resolveRate(
        fromCurrency: normalized,
        toCurrency: _baseCurrency,
        preferMarketRate: preferMarketRate,
      ),
      _loadNativeCurrencyPrices(normalized),
    ]);
    if (!mounted || _currency != normalized) return;

    final resolution = results[0] as ExchangeRateResolution;
    _applyCurrencyAndRate(normalized, resolution.rate, resolution.source);
  }

  Future<void> _promptCustomCurrency() async {
    final isSw = Localizations.localeOf(context).languageCode == 'sw';
    final controller = TextEditingController();
    try {
      final entered = await showDialog<String>(
        context: context,
        builder: (dialogCtx) => AlertDialog(
          title: Text(isSw ? 'Weka Msimbo wa Sarafu' : 'Enter Currency Code'),
          content: TextField(
            controller: controller,
            autofocus: true,
            maxLength: 3,
            textCapitalization: TextCapitalization.characters,
            decoration: InputDecoration(
              labelText: isSw ? 'Msimbo wa ISO-4217' : 'ISO-4217 Code',
              hintText: 'e.g. INR, JPY, CAD',
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogCtx).pop(),
              child: Text(isSw ? 'Ghairi' : 'Cancel'),
            ),
            FilledButton(
              onPressed: () {
                final code = controller.text.trim().toUpperCase();
                if (RegExp(r'^[A-Z]{3}$').hasMatch(code)) {
                  Navigator.of(dialogCtx).pop(code);
                }
              },
              child: Text(isSw ? 'Tumia' : 'Apply'),
            ),
          ],
        ),
      );
      if (entered != null && mounted) {
        if (!CurrencyRegistry.isKnownCode(entered) &&
            !_customCurrencies.contains(entered)) {
          _customCurrencies.add(entered);
        }
        await _onCurrencySelected(entered);
      }
    } finally {
      controller.dispose();
    }
  }

  @override
  Widget build(BuildContext context) {
    final loc = context.loc;
    final isSw = Localizations.localeOf(context).languageCode == 'sw';
    final customersState = ref.watch(customersControllerProvider);
    final customerItems = customersState is CustomersLoaded
        ? customersState.items
        : const <Map<String, dynamic>>[];
    final customerIds = <String, String>{
      for (final customer in customerItems)
        if (customer['id'] is String)
          customer['id'] as String:
              ((customer['name'] as String?) ?? '').trim(),
    };

    final settingsState = ref.watch(settingsControllerProvider);
    final org =
        settingsState is SettingsLoaded ? settingsState.organization : null;
    if (org != null) {
      _syncDefaultsFromOrganization(org);
    }

    final textPrimary = AppColors.resolveTextPrimary(context);
    final textSecondary = AppColors.resolveTextSecondary(context);
    final cardBg = AppColors.resolveCardBackground(context);
    final borderColor = AppColors.resolveBorder(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    void navigateBack() {
      if (_step > 0) {
        setState(() => _step--);
      } else {
        if (context.canPop()) {
          context.pop();
        } else {
          context.go(Routes.invoices);
        }
      }
    }

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        navigateBack();
      },
      child: Scaffold(
        appBar: AppBar(
          leading: IconButton(
            icon: const Icon(Icons.arrow_back),
            tooltip: isSw ? 'Rudi' : 'Back',
            onPressed: navigateBack,
          ),
          title: Text(loc.invoiceNewTitle),
          actions: [
            TextButton.icon(
              onPressed: () async {
                await showInvoiceBrandingSheet(context);
                if (mounted) {
                  setState(() => _prefilledFromOrg = false);
                }
              },
              icon: const Icon(Icons.palette_outlined, size: 18),
              label: Text(isSw ? 'Nembo & Benki' : 'Logo & Bank'),
            ),
          ],
        ),
        body: WaveBackground(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
            children: [
              _WizardStepper(
                step: _step,
                isSwahili: isSw,
                onTap: (i) {
                  if (i < _step) setState(() => _step = i);
                },
              ),
              const SizedBox(height: 10),
              if (org != null) _SenderChip(organization: org, isSwahili: isSw),
              const SizedBox(height: 12),
              if (_step == 0) ...[
                // 2. Document Type & Tracking Metadata Card
                Card(
                  elevation: isDark ? 0 : 0.5,
                  color: cardBg,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                    side: BorderSide(color: borderColor),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _SectionHeader(
                          icon: Icons.description_outlined,
                          title: isSw
                              ? '1. Aina ya Hati & Tarehe'
                              : '1. Document Type & Dates',
                        ),
                        const SizedBox(height: 10),
                        Wrap(
                          spacing: 8,
                          runSpacing: 6,
                          children: [
                            for (final docTitle in _documentTitles)
                              ChoiceChip(
                                label: Text(docTitle),
                                selected: _documentTitle == docTitle,
                                selectedColor: AppColors.primaryContainer,
                                backgroundColor:
                                    AppColors.resolveSurfaceSecondary(context),
                                side: BorderSide(
                                  color: _documentTitle == docTitle
                                      ? AppColors.primary
                                      : borderColor,
                                ),
                                labelStyle: TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: _documentTitle == docTitle
                                      ? FontWeight.w700
                                      : FontWeight.w600,
                                  color: _documentTitle == docTitle
                                      ? AppColors.primary
                                      : textPrimary,
                                ),
                                onSelected: (_) => setState(() {
                                  _documentTitle = docTitle;
                                  final orgState =
                                      ref.read(settingsControllerProvider);
                                  final vatRate = (orgState is SettingsLoaded &&
                                          orgState.organization.defaultVatRate >
                                              0)
                                      ? orgState.organization.defaultVatRate
                                      : 18.0;
                                  if (docTitle == 'TAX INVOICE') {
                                    for (final line in _lines) {
                                      if (line.taxRatePercent == 0) {
                                        line.taxRatePercent = vatRate;
                                      }
                                    }
                                  } else {
                                    for (final line in _lines) {
                                      line.taxRatePercent = 0;
                                    }
                                  }
                                }),
                              ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        _buildCurrencyCardContent(
                          context: context,
                          isSw: isSw,
                          textPrimary: textPrimary,
                          textSecondary: textSecondary,
                          cardBg: cardBg,
                        ),
                        const SizedBox(height: 12),
                        Text(
                          isSw
                              ? 'Masharti ya Malipo (Payment Terms)'
                              : 'Payment Terms',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: textSecondary,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Wrap(
                          spacing: 8,
                          runSpacing: 6,
                          children: [
                            for (final (term, days) in _paymentTermPresets)
                              ChoiceChip(
                                label: Text(term),
                                selected: _paymentTerms == term,
                                selectedColor: AppColors.primaryContainer,
                                backgroundColor:
                                    AppColors.resolveSurfaceSecondary(context),
                                side: BorderSide(
                                  color: _paymentTerms == term
                                      ? AppColors.primary
                                      : borderColor,
                                ),
                                labelStyle: TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: _paymentTerms == term
                                      ? FontWeight.w700
                                      : FontWeight.w600,
                                  color: _paymentTerms == term
                                      ? AppColors.primary
                                      : textPrimary,
                                ),
                                onSelected: (_) =>
                                    _applyPaymentTermPreset(term, days),
                              ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Expanded(
                              child: TextField(
                                controller: _issueDateController,
                                readOnly: true,
                                style: TextStyle(
                                  color: textPrimary,
                                  fontWeight: FontWeight.w500,
                                ),
                                decoration: InputDecoration(
                                  labelText: isSw
                                      ? 'Tarehe ya Kutolewa'
                                      : 'Issue Date',
                                  prefixIcon: const Icon(Icons.calendar_today,
                                      size: 18),
                                ),
                                onTap: _pickIssueDate,
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: TextField(
                                controller: _dueDateController,
                                readOnly: true,
                                style: TextStyle(
                                  color: textPrimary,
                                  fontWeight: FontWeight.w500,
                                ),
                                decoration: InputDecoration(
                                  labelText: loc.invoiceDueDate,
                                  hintText: 'YYYY-MM-DD',
                                  prefixIcon: const Icon(Icons.event_outlined,
                                      size: 18),
                                ),
                                onTap: _pickDueDate,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        TextField(
                          controller: _referenceController,
                          style: TextStyle(
                            color: textPrimary,
                            fontWeight: FontWeight.w500,
                          ),
                          decoration: InputDecoration(
                            labelText: isSw
                                ? 'Namba ya Kumbukumbu / LPO / Nukuu (Hiari)'
                                : 'Reference / PO / Quote Number (Optional)',
                            hintText: isSw
                                ? 'Mfano: PO-2026-089 au Mkataba #12'
                                : 'e.g. PO-2026-089 or Quote #104',
                            prefixIcon: const Icon(Icons.tag, size: 18),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

                const SizedBox(height: 12),

                // 3. Client ("Bill To") Card
                Card(
                  elevation: isDark ? 0 : 0.5,
                  color: cardBg,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                    side: BorderSide(color: borderColor),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _SectionHeader(
                          icon: Icons.person_outline,
                          title: isSw
                              ? '2. Taarifa za Mteja / Mpokeaji (Bill To)'
                              : '2. Receiver ("Bill To") Details',
                        ),
                        const SizedBox(height: 10),
                        if (customerIds.isNotEmpty) ...[
                          DropdownButtonFormField<String>(
                            key: ValueKey(_customerId),
                            initialValue: customerIds.containsKey(_customerId)
                                ? _customerId
                                : null,
                            isExpanded: true,
                            dropdownColor: cardBg,
                            style: TextStyle(
                              color: textPrimary,
                              fontSize: 14,
                              fontWeight: FontWeight.w500,
                            ),
                            decoration: InputDecoration(
                              labelText: isSw
                                  ? 'Chagua Mteja Aliyehifadhiwa (Hiari)'
                                  : 'Select Saved Customer (Optional)',
                              prefixIcon: const Icon(
                                Icons.people_alt_outlined,
                                size: 18,
                              ),
                            ),
                            items: [
                              DropdownMenuItem<String>(
                                value: null,
                                child: Text(
                                  isSw
                                      ? 'Mteja Mpya (Jaza taarifa hapa chini)'
                                      : 'New / Custom Receiver (Enter details below)',
                                  style: TextStyle(color: textPrimary),
                                ),
                              ),
                              for (final entry in customerIds.entries)
                                DropdownMenuItem<String>(
                                  value: entry.key,
                                  child: Text(
                                    entry.value,
                                    style: TextStyle(color: textPrimary),
                                  ),
                                ),
                            ],
                            onChanged: (value) =>
                                _onSelectCustomer(value, customerItems),
                          ),
                          const SizedBox(height: 10),
                        ],
                        Row(
                          children: [
                            Expanded(
                              flex: 3,
                              child: TextField(
                                controller: _customerNameController,
                                onChanged: (val) {
                                  final selectedName = _customerId != null
                                      ? customerIds[_customerId]
                                      : null;
                                  setState(() {
                                    if (selectedName != null &&
                                        val.trim() != selectedName.trim()) {
                                      _customerId = null;
                                    }
                                  });
                                },
                                style: TextStyle(
                                  color: textPrimary,
                                  fontWeight: FontWeight.w500,
                                ),
                                decoration: InputDecoration(
                                  labelText: isSw
                                      ? 'Jina la Mteja / Kampuni *'
                                      : 'Receiver / Company Name *',
                                  hintText: isSw
                                      ? 'Mfano: Kilimanjaro Logistics Ltd'
                                      : 'e.g. Acme Builders Ltd',
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              flex: 2,
                              child: TextField(
                                controller: _customerPhoneController,
                                keyboardType: TextInputType.phone,
                                onChanged: (_) => setState(() {}),
                                style: TextStyle(
                                  color: textPrimary,
                                  fontWeight: FontWeight.w500,
                                ),
                                decoration: InputDecoration(
                                  labelText:
                                      isSw ? 'Simu ya Mteja' : 'Receiver Phone',
                                  hintText: '+255...',
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            Expanded(
                              flex: 3,
                              child: TextField(
                                controller: _customerAddressController,
                                onChanged: (_) => setState(() {}),
                                style: TextStyle(
                                  color: textPrimary,
                                  fontWeight: FontWeight.w500,
                                ),
                                decoration: InputDecoration(
                                  labelText: isSw
                                      ? 'Anwani / Mahali pa Mteja'
                                      : 'Receiver Address / Location',
                                  hintText: isSw
                                      ? 'Mfano: Sinza Mori, Dar es Salaam'
                                      : 'e.g. Plot 42, Nyerere Rd, Dar es Salaam',
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              flex: 2,
                              child: TextField(
                                controller: _customerTinController,
                                onChanged: (_) => setState(() {}),
                                style: TextStyle(
                                  color: textPrimary,
                                  fontWeight: FontWeight.w500,
                                ),
                                decoration: InputDecoration(
                                  labelText:
                                      isSw ? 'TIN ya Mteja' : 'Receiver TIN',
                                  hintText: '123-456-789',
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            Expanded(
                              child: TextField(
                                controller: _customerAttentionController,
                                onChanged: (_) => setState(() {}),
                                style: TextStyle(
                                  color: textPrimary,
                                  fontWeight: FontWeight.w500,
                                ),
                                decoration: InputDecoration(
                                  labelText: isSw
                                      ? 'Kwa Uangalizi wa (Attn)'
                                      : 'Attention / Contact Person',
                                  hintText: isSw
                                      ? 'Mfano: Meneja Manunuzi'
                                      : 'e.g. Procurement Manager',
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: TextField(
                                controller: _customerEmailController,
                                keyboardType: TextInputType.emailAddress,
                                onChanged: (_) => setState(() {}),
                                style: TextStyle(
                                  color: textPrimary,
                                  fontWeight: FontWeight.w500,
                                ),
                                decoration: InputDecoration(
                                  labelText: isSw
                                      ? 'Barua Pepe ya Mteja'
                                      : 'Receiver Email',
                                  hintText: 'client@company.co.tz',
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        TextField(
                          controller: _customerVrnController,
                          onChanged: (_) => setState(() {}),
                          style: TextStyle(
                            color: textPrimary,
                            fontWeight: FontWeight.w500,
                          ),
                          decoration: InputDecoration(
                            labelText: isSw
                                ? 'VRN ya Mteja (Usajili wa VAT - Hiari)'
                                : 'Receiver VRN (VAT Registration - Optional)',
                            hintText: isSw
                                ? 'Mfano: 40-123456-X'
                                : 'e.g. 40-123456-X',
                          ),
                        ),
                        if (_customerNameController.text.trim().isEmpty) ...[
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              const Icon(
                                Icons.info_outline,
                                size: 15,
                                color: AppColors.primary,
                              ),
                              const SizedBox(width: 6),
                              Expanded(
                                child: Text(
                                  isSw
                                      ? 'Andika jina la mteja au kampuni kuendelea hatua inayofuata.'
                                      : 'Enter the receiver or company name to continue to the next step.',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: textSecondary,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ],
              if (_step == 1) ...[
                // Currency & Exchange Rate Card directly inside the Item List
                Card(
                  elevation: isDark ? 0 : 0.5,
                  color: cardBg,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                    side: BorderSide(color: borderColor),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _SectionHeader(
                          icon: Icons.currency_exchange,
                          title: isSw
                              ? 'Sarafu & Kiwango cha Ankara'
                              : 'Invoice Currency & Rate',
                        ),
                        const SizedBox(height: 10),
                        _buildCurrencyCardContent(
                          context: context,
                          isSw: isSw,
                          textPrimary: textPrimary,
                          textSecondary: textSecondary,
                          cardBg: cardBg,
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                // 4. Itemised Line Items Section
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    _SectionHeader(
                      icon: Icons.format_list_numbered_outlined,
                      title: isSw
                          ? '3. Bidhaa au Huduma (Line Items)'
                          : '3. Itemised Products / Services',
                    ),
                    TextButton.icon(
                      onPressed: _pickFromCatalogForNewLine,
                      icon: const Icon(Icons.inventory_2_outlined, size: 18),
                      label: Text(isSw ? 'Chagua Katalogi' : 'From Catalog'),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                for (var i = 0; i < _lines.length; i++)
                  _LineCard(
                    index: i,
                    inputs: _lines[i],
                    currency: _currency,
                    unitsOfMeasure: _unitsOfMeasure,
                    canRemove: _lines.length > 1,
                    isSwahili: isSw,
                    onChanged: () => setState(() {}),
                    onUnitPriceChanged: () {
                      final line = _lines[i];
                      line.baseUnitPrice = line.parsedUnitPrice * _exchangeRate;
                      setState(() {});
                    },
                    onPickCatalog: () => _pickProductForLine(_lines[i]),
                    onRemove: () {
                      setState(() {
                        final removed = _lines.removeAt(i);
                        removed.dispose();
                      });
                    },
                  ),
                Align(
                  alignment: Alignment.centerLeft,
                  child: OutlinedButton.icon(
                    onPressed: () => setState(() => _lines.add(_LineInputs())),
                    icon: const Icon(Icons.add),
                    label: Text(loc.invoiceAddLine),
                  ),
                ),
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.resolveSurfaceSecondary(context),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: borderColor),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        isSw ? 'Jumla ya Bidhaa' : 'Items Subtotal',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: textSecondary,
                        ),
                      ),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(
                            formatMoney(_subtotal, symbol: _currency),
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w800,
                              color: textPrimary,
                            ),
                          ),
                          if (_currency != _baseCurrency)
                            Text(
                              loc.invoiceBaseEquivalent(
                                formatMoney(
                                  _subtotal * _exchangeRate,
                                  symbol: _baseCurrency,
                                ),
                              ),
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: textSecondary,
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
              if (_step == 2) ...[
                // 5. Financial Summary & Initial Deposit Card
                Card(
                  elevation: isDark ? 0 : 0.5,
                  color: cardBg,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                    side: BorderSide(color: borderColor),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _SectionHeader(
                          icon: Icons.calculate_outlined,
                          title: isSw
                              ? '4. Muhtasari wa Fedha & Malipo ya Awali'
                              : '4. Financial Summary & Deposit',
                        ),
                        const SizedBox(height: 12),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              isSw ? 'Jumla Ndogo (Subtotal)' : 'Subtotal',
                              style: TextStyle(
                                color: textSecondary,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                            Text(
                              formatMoney(_subtotal, symbol: _currency),
                              style: TextStyle(
                                fontWeight: FontWeight.w700,
                                color: textPrimary,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        TextField(
                          controller: _invoiceDiscountController,
                          style: TextStyle(
                            color: textPrimary,
                            fontWeight: FontWeight.w500,
                          ),
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          onChanged: (_) {
                            _baseInvoiceDiscount =
                                _invoiceDiscount * _exchangeRate;
                            setState(() {});
                          },
                          decoration: InputDecoration(
                            labelText: isSw
                                ? 'Punguzo la Ankara ($_currency)'
                                : 'Invoice Discount ($_currency - Optional)',
                            prefixIcon:
                                const Icon(Icons.discount_outlined, size: 18),
                          ),
                        ),
                        if (_totalTax > 0) ...[
                          const SizedBox(height: 10),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                isSw ? 'VAT (Kodi ya Ongezeko)' : 'VAT Amount',
                                style: const TextStyle(
                                  color: Color(0xFF2563EB),
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              Text(
                                formatMoney(_totalTax, symbol: _currency),
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                  color: Color(0xFF2563EB),
                                ),
                              ),
                            ],
                          ),
                        ],
                        const Divider(height: 20),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              loc.invoiceTotal,
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w800,
                                color: textPrimary,
                              ),
                            ),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                Text(
                                  formatMoney(_totalAmount, symbol: _currency),
                                  style: TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w800,
                                    color: textPrimary,
                                  ),
                                ),
                                if (_currency != _baseCurrency)
                                  Text(
                                    loc.invoiceBaseEquivalent(
                                      formatMoney(
                                        _totalAmount * _exchangeRate,
                                        symbol: _baseCurrency,
                                      ),
                                    ),
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w600,
                                      color: textSecondary,
                                    ),
                                  ),
                              ],
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        SwitchListTile.adaptive(
                          contentPadding: EdgeInsets.zero,
                          title: Text(
                            isSw
                                ? 'Weka Malipo ya Awali / Advance (Deposit)'
                                : 'Record Initial Deposit / Advance Paid',
                            style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w600,
                              color: textPrimary,
                            ),
                          ),
                          value: _hasInitialDeposit,
                          onChanged: (val) =>
                              setState(() => _hasInitialDeposit = val),
                        ),
                        if (_hasInitialDeposit) ...[
                          const SizedBox(height: 8),
                          for (var i = 0;
                              i < _initialPaymentEntries.length;
                              i++) ...[
                            Container(
                              padding: const EdgeInsets.all(12),
                              margin: const EdgeInsets.only(bottom: 8),
                              decoration: BoxDecoration(
                                color:
                                    AppColors.resolveSurfaceSecondary(context),
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(color: borderColor),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  Row(
                                    mainAxisAlignment:
                                        MainAxisAlignment.spaceBetween,
                                    children: [
                                      Text(
                                        isSw
                                            ? 'Njia ya Malipo #${i + 1}'
                                            : 'Payment Entry #${i + 1}',
                                        style: const TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w700,
                                          color: AppColors.primary,
                                        ),
                                      ),
                                      if (_initialPaymentEntries.length > 1)
                                        InkWell(
                                          onTap: () {
                                            setState(() {
                                              final removed =
                                                  _initialPaymentEntries
                                                      .removeAt(i);
                                              removed.dispose();
                                            });
                                          },
                                          borderRadius:
                                              BorderRadius.circular(16),
                                          child: const Padding(
                                            padding: EdgeInsets.all(4),
                                            child: Icon(
                                              Icons.close,
                                              size: 16,
                                              color: AppColors.error,
                                            ),
                                          ),
                                        ),
                                    ],
                                  ),
                                  const SizedBox(height: 8),
                                  Row(
                                    children: [
                                      Expanded(
                                        flex: 3,
                                        child: TextField(
                                          controller: _initialPaymentEntries[i]
                                              .amountController,
                                          style: TextStyle(
                                            color: textPrimary,
                                            fontWeight: FontWeight.w500,
                                          ),
                                          keyboardType: const TextInputType
                                              .numberWithOptions(decimal: true),
                                          onChanged: (_) {
                                            final entry =
                                                _initialPaymentEntries[i];
                                            entry.baseAmount =
                                                entry.amount * _exchangeRate;
                                            setState(() {});
                                          },
                                          decoration: InputDecoration(
                                            labelText: isSw
                                                ? 'Kiasi ($_currency)'
                                                : 'Amount ($_currency)',
                                            isDense: true,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        flex: 3,
                                        child: DropdownButtonFormField<String>(
                                          initialValue:
                                              _initialPaymentEntries[i].method,
                                          isExpanded: true,
                                          dropdownColor: cardBg,
                                          style: TextStyle(
                                            color: textPrimary,
                                            fontSize: 13,
                                            fontWeight: FontWeight.w500,
                                          ),
                                          decoration: InputDecoration(
                                            labelText: loc.invoicePaymentMethod,
                                            isDense: true,
                                          ),
                                          items: [
                                            for (final method
                                                in _paymentMethods)
                                              DropdownMenuItem(
                                                value: method,
                                                child: Text(
                                                  method,
                                                  style: TextStyle(
                                                      color: textPrimary),
                                                ),
                                              ),
                                          ],
                                          onChanged: (val) {
                                            if (val != null) {
                                              setState(() =>
                                                  _initialPaymentEntries[i]
                                                      .method = val);
                                            }
                                          },
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 8),
                                  TextField(
                                    controller: _initialPaymentEntries[i]
                                        .referenceController,
                                    style: TextStyle(
                                      color: textPrimary,
                                      fontWeight: FontWeight.w500,
                                    ),
                                    onChanged: (_) => setState(() {}),
                                    decoration: InputDecoration(
                                      labelText: loc.invoicePaymentReference,
                                      hintText: isSw
                                          ? 'Namba ya Kumbukumbu / Muamala'
                                          : 'Tx / Receipt / Ref No',
                                      isDense: true,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                          Align(
                            alignment: Alignment.centerLeft,
                            child: OutlinedButton.icon(
                              onPressed: () {
                                setState(() {
                                  _initialPaymentEntries.add(
                                    _InitialPaymentEntry(
                                      method: _paymentMethods.first,
                                    ),
                                  );
                                });
                              },
                              icon: const Icon(Icons.add, size: 16),
                              label: Text(
                                isSw
                                    ? 'Ongeza Njia Nyingine (Split Deposit)'
                                    : 'Add Another Payment (Split Deposit)',
                                style: const TextStyle(fontSize: 12),
                              ),
                            ),
                          ),
                          if (_initialPaymentEntries.length > 1) ...[
                            const SizedBox(height: 6),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  isSw
                                      ? 'Jumla ya Amana / Advance:'
                                      : 'Total Deposit Paid:',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color: textSecondary,
                                  ),
                                ),
                                Text(
                                  formatMoney(_initialPaid, symbol: _currency),
                                  style: const TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.primary,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ],
                        const SizedBox(height: 10),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 10,
                          ),
                          decoration: BoxDecoration(
                            color: isDark
                                ? const Color(0xFF1E293B)
                                : Theme.of(context)
                                    .colorScheme
                                    .primary
                                    .withValues(alpha: 0.08),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(
                              color: isDark
                                  ? const Color(0xFF334155)
                                  : Theme.of(context)
                                      .colorScheme
                                      .primary
                                      .withValues(alpha: 0.25),
                            ),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                isSw ? 'SALIO LA KULIPWA' : 'BALANCE DUE',
                                style: TextStyle(
                                  color: isDark
                                      ? const Color(0xFF93C5FD)
                                      : Theme.of(context).colorScheme.primary,
                                  fontWeight: FontWeight.w800,
                                  fontSize: 13,
                                ),
                              ),
                              Text(
                                formatMoney(_balanceDue, symbol: _currency),
                                style: TextStyle(
                                  color: isDark
                                      ? Colors.white
                                      : Theme.of(context).colorScheme.primary,
                                  fontWeight: FontWeight.w900,
                                  fontSize: 15,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

                const SizedBox(height: 12),

                _SenderInfoCard(
                  isSwahili: isSw,
                  organization: org,
                  onOpenProfile: () async {
                    await showInvoiceBrandingSheet(context);
                    if (mounted) {
                      setState(() => _prefilledFromOrg = false);
                    }
                  },
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _notesController,
                  maxLines: 2,
                  style: TextStyle(
                    color: textPrimary,
                    fontWeight: FontWeight.w500,
                  ),
                  decoration: InputDecoration(
                    labelText: loc.invoiceNotes,
                    hintText: isSw
                        ? 'Maelezo ya ziada kwa ankara hii (hiari)...'
                        : 'Optional note for this invoice...',
                  ),
                ),
              ],
              if (_step == 3) ...[
                _ReviewCard(
                  isSwahili: isSw,
                  organization: org ?? const Organization(),
                  draftInvoice: _buildDraftPreviewInvoice(org),
                  onEditCustomer: () => setState(() => _step = 0),
                  onEditItems: () => setState(() => _step = 1),
                  onEditPayment: () => setState(() => _step = 2),
                  onConfigureBranding: () async {
                    await showInvoiceBrandingSheet(context);
                    if (mounted) {
                      setState(() => _prefilledFromOrg = false);
                    }
                  },
                ),
              ],
              if (_error != null) ...[
                const SizedBox(height: 12),
                Text(_error!, style: const TextStyle(color: AppColors.error)),
              ],
            ],
          ),
        ),
        bottomNavigationBar: Container(
          decoration: BoxDecoration(
            color: AppColors.resolveCardBackground(context),
            border: Border(
              top: BorderSide(
                color: AppColors.resolveBorder(context),
              ),
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(
                  alpha: Theme.of(context).brightness == Brightness.dark
                      ? 0.25
                      : 0.05,
                ),
                blurRadius: 8,
                offset: const Offset(0, -2),
              ),
            ],
          ),
          child: SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
              child: Row(
                children: [
                  if (_step > 0)
                    OutlinedButton(
                      onPressed: _saving ? null : () => setState(() => _step--),
                      child: Text(isSw ? 'Rudi' : 'Back'),
                    ),
                  if (_step > 0) const SizedBox(width: 12),
                  Expanded(
                    child: SizedBox(
                      height: 50,
                      child: FilledButton.icon(
                        onPressed: _step < 3
                            ? (_canContinue
                                ? () => setState(() => _step++)
                                : null)
                            : (_canSave ? _save : null),
                        icon: _saving
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : Icon(
                                _step < 3
                                    ? Icons.arrow_forward
                                    : Icons.check_circle_outline,
                              ),
                        label: Text(
                          _step < 2
                              ? (isSw ? 'Endelea' : 'Continue')
                              : _step == 2
                                  ? (isSw ? 'Kagua Ankara' : 'Review invoice')
                                  : loc.invoiceSave,
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _pickIssueDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _issueDate,
      firstDate: now.subtract(const Duration(days: 365 * 2)),
      lastDate: now.add(const Duration(days: 365 * 2)),
    );
    if (picked == null) return;
    setState(() {
      _issueDate = picked;
      _issueDateController.text = _isoDate(picked);
    });
  }

  Future<void> _pickDueDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _dueDate ?? now.add(const Duration(days: 14)),
      firstDate: now.subtract(const Duration(days: 365)),
      lastDate: now.add(const Duration(days: 365 * 3)),
    );
    if (picked == null) return;
    setState(() {
      _dueDate = picked;
      _dueDateController.text = _isoDate(picked);
    });
  }

  Future<void> _pickFromCatalogForNewLine() async {
    final targetLine = _lines.firstWhere(
      (l) => l.description.text.trim().isEmpty,
      orElse: () {
        final added = _LineInputs();
        setState(() => _lines.add(added));
        return added;
      },
    );
    await _pickProductForLine(targetLine);
  }

  Future<void> _pickProductForLine(_LineInputs line) async {
    final productsState = ref.read(productsControllerProvider);
    final items = productsState is ProductsLoaded
        ? productsState.items
        : const <Product>[];
    final prices = productsState is ProductsLoaded
        ? productsState.prices
        : const <String, double>{};

    if (items.isEmpty) {
      await ref.read(productsControllerProvider.notifier).load();
    }
    if (!mounted) return;

    final updatedState = ref.read(productsControllerProvider);
    final availableProducts =
        updatedState is ProductsLoaded ? updatedState.items : items;
    final availablePrices =
        updatedState is ProductsLoaded ? updatedState.prices : prices;

    final nativePrices = await _loadNativeCurrencyPrices(_currency);
    if (!mounted) return;

    final selected = await showModalBottomSheet<Product>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.resolveCardBackground(context),
      builder: (sheetCtx) => _CatalogPickerSheet(
        products: availableProducts,
        prices: availablePrices,
        nativeCurrencyPrices: nativePrices,
        currency: _currency,
        baseCurrency: _baseCurrency,
        exchangeRate: _exchangeRate,
      ),
    );

    if (selected != null && mounted) {
      final basePrice = availablePrices[selected.id] ?? selected.costPrice ?? 0;
      final nativePrice = nativePrices[selected.id];
      final effectivePrice = (nativePrice != null && nativePrice > 0)
          ? nativePrice
          : (_currency == _baseCurrency
              ? basePrice
              : roundToCurrency(basePrice / _exchangeRate, _currency));

      setState(() {
        line.productId = selected.id;
        line.sku = selected.sku;
        line.description.text = selected.name;
        line.baseUnitPrice = basePrice > 0
            ? basePrice
            : (effectivePrice > 0 ? effectivePrice * _exchangeRate : null);
        if (effectivePrice > 0) {
          line.unitPrice.text =
              CurrencyRegistry.formatInputValue(effectivePrice, _currency);
        }
        line.unitOfMeasure =
            selected.productType == ProductType.service ? 'Service' : 'Pcs';
      });
    }
  }

  Future<void> _save() async {
    if (_saving) return;
    _saving = true;
    setState(() {
      _error = null;
    });

    final drafts = _lines
        .where((line) => line.description.text.trim().isNotEmpty)
        .map(
          (line) => InvoiceDraftLine(
            productId: line.productId,
            sku: line.sku,
            description: line.description.text.trim(),
            unitOfMeasure: line.unitOfMeasure,
            quantity: line.parsedQuantity,
            unitPrice: line.parsedUnitPrice,
            discountAmount: line.parsedDiscount,
            taxRatePercent: line.taxRatePercent,
          ),
        )
        .toList(growable: false);

    final initialPaymentsList = <CustomerInvoicePayment>[];
    if (_hasInitialDeposit) {
      for (final entry in _initialPaymentEntries) {
        if (entry.amount > 0) {
          initialPaymentsList.add(
            CustomerInvoicePayment(
              id: const Uuid().v4(),
              amount: entry.amount,
              method: entry.method,
              reference: entry.reference,
              paidAtUtc: DateTime.now().toUtc(),
            ),
          );
        }
      }
    }

    final orgState = ref.read(settingsControllerProvider);
    final tplConfig = ref
        .read(documentTemplateControllerProvider)
        .currentInvoiceConfiguration;
    final orgPrefix =
        orgState is SettingsLoaded ? orgState.organization.invoicePrefix : null;
    final prefix = (orgPrefix != null && orgPrefix.trim().isNotEmpty)
        ? orgPrefix
        : tplConfig.invoicePrefix;

    if (_currency != _baseCurrency && _exchangeRate > 0) {
      await ref.read(exchangeRateServiceProvider).rememberPairRate(
            fromCurrency: _currency,
            toCurrency: _baseCurrency,
            rate: _exchangeRate,
          );
    }

    final invoice = await ref.read(invoicesControllerProvider.notifier).create(
          id: _invoiceId,
          lines: drafts,
          currency: _currency,
          exchangeRate: _exchangeRate,
          baseCurrency: _baseCurrency,
          documentTitle: _documentTitle,
          referenceNumber: _referenceController.text,
          paymentTerms: _paymentTerms,
          customerId: _customerId,
          customerName: _customerNameController.text,
          customerAttention: _customerAttentionController.text,
          customerPhone: _customerPhoneController.text,
          customerEmail: _customerEmailController.text,
          customerAddress: _customerAddressController.text,
          customerTin: _customerTinController.text,
          customerVrn: _customerVrnController.text,
          issueDate: _issueDate,
          dueDate: _dueDate,
          discountAmount: _invoiceDiscount,
          initialAmountPaid: _initialPaid,
          initialPayments: initialPaymentsList,
          paymentMethod: initialPaymentsList.isNotEmpty
              ? initialPaymentsList.map((p) => p.method).join(', ')
              : null,
          paymentReference: initialPaymentsList.isNotEmpty
              ? initialPaymentsList
                  .map((p) => p.reference)
                  .whereType<String>()
                  .where((r) => r.isNotEmpty)
                  .join(', ')
              : null,
          notes: _notesController.text,
          paymentInstructions: _paymentInstructionsController.text,
          authorizedSignatoryName: _signatoryNameController.text,
          authorizedSignatoryTitle: _signatoryTitleController.text,
          invoicePrefix: prefix,
        );

    if (!mounted) return;
    setState(() => _saving = false);
    if (invoice == null) {
      final state = ref.read(invoicesControllerProvider);
      setState(
        () => _error = state is InvoicesFailure
            ? state.message
            : 'Ankara haikuweza kuhifadhiwa.',
      );
      return;
    }
    if (context.canPop()) {
      context.pushReplacement(Routes.invoiceDetail(invoice.id));
    } else {
      context.go(Routes.invoiceDetail(invoice.id));
    }
  }

  Widget _buildCurrencyCardContent({
    required BuildContext context,
    required bool isSw,
    required Color textPrimary,
    required Color textSecondary,
    required Color cardBg,
  }) {
    final loc = context.loc;
    final availableCodes = <String>[
      for (final preset in CurrencyRegistry.presets) preset.code,
      ..._customCurrencies,
    ];
    if (!availableCodes.contains(_currency)) {
      availableCodes.add(_currency);
    }

    final sourceLabel = switch (_rateSource) {
      'live' => isSw ? 'Kiwango cha sasa' : 'Live rate',
      'cache' => isSw ? 'Kimehifadhiwa' : 'Cached rate',
      'remembered' => isSw ? 'Kilichotumika mwisho' : 'Last used',
      'manual' => isSw ? 'Kimewekwa nawe' : 'Custom rate',
      'fallback' => isSw ? 'Kiwango cha msingi' : 'Offline baseline',
      _ => '',
    };

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        DropdownButtonFormField<String>(
          key: ValueKey('currency_$_currency'),
          initialValue: _currency,
          isExpanded: true,
          dropdownColor: cardBg,
          style: TextStyle(
            color: textPrimary,
            fontSize: 14,
            fontWeight: FontWeight.w600,
          ),
          decoration: InputDecoration(
            labelText: loc.invoiceCurrency,
            prefixIcon: const Icon(Icons.currency_exchange, size: 18),
          ),
          items: [
            for (final code in availableCodes)
              DropdownMenuItem<String>(
                value: code,
                child: () {
                  final info = CurrencyRegistry.find(code);
                  final label = CurrencyRegistry.isKnownCode(code)
                      ? '${info.code} — ${isSw ? info.nameSw : info.nameEn}'
                      : info.code;
                  return Text(
                    label,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: textPrimary),
                  );
                }(),
              ),
            DropdownMenuItem<String>(
              value: '__CUSTOM__',
              child: Text(
                isSw
                    ? '+ Sarafu Nyingine (ISO code)...'
                    : '+ Other Currency (ISO code)...',
                style: const TextStyle(
                  color: AppColors.primary,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
          onChanged: (val) {
            if (val == null) return;
            if (val == '__CUSTOM__') {
              _promptCustomCurrency();
              return;
            }
            _onCurrencySelected(val);
          },
        ),
        if (_currency != _baseCurrency) ...[
          const SizedBox(height: 10),
          TextField(
            controller: _exchangeRateController,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            style: TextStyle(
              color: textPrimary,
              fontWeight: FontWeight.w600,
            ),
            onChanged: (raw) {
              final parsed = double.tryParse(raw.trim());
              if (parsed != null && parsed > 0) {
                _applyCurrencyAndRate(
                  _currency,
                  parsed,
                  'manual',
                  updateControllerText: false,
                );
              }
            },
            decoration: InputDecoration(
              labelText:
                  '${loc.invoiceExchangeRate} (1 $_currency = ? $_baseCurrency)',
              helperText: sourceLabel.isNotEmpty
                  ? '$sourceLabel • 1 $_currency = ${ExchangeRateService.formatRateDisplay(_exchangeRate)} $_baseCurrency'
                  : loc.invoiceRateHelper(_currency, _baseCurrency),
              helperStyle: TextStyle(color: textSecondary, fontSize: 11.5),
              prefixText: '1 $_currency = ',
              suffixText: ' $_baseCurrency',
              suffixIcon: _loadingRate
                  ? const Padding(
                      padding: EdgeInsets.all(12),
                      child: SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                    )
                  : IconButton(
                      icon: const Icon(Icons.sync, size: 18),
                      tooltip: isSw
                          ? 'Vuta kiwango cha sasa'
                          : 'Fetch live market rate',
                      onPressed: () => _onCurrencySelected(
                        _currency,
                        preferMarketRate: true,
                      ),
                    ),
            ),
          ),
        ],
      ],
    );
  }

  static String _isoDate(DateTime value) =>
      '${value.year}-${value.month.toString().padLeft(2, '0')}-'
      '${value.day.toString().padLeft(2, '0')}';
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({required this.icon, required this.title});

  final IconData icon;
  final String title;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 18, color: AppColors.primary),
        const SizedBox(width: 8),
        Text(
          title,
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w700,
            color: AppColors.resolveTextPrimary(context),
          ),
        ),
      ],
    );
  }
}

class _LineInputs {
  String? productId;
  String? sku;
  String unitOfMeasure = 'Pcs';
  double? baseUnitPrice;
  double? baseDiscount;
  final description = TextEditingController();
  final quantity = TextEditingController(text: '1');
  final unitPrice = TextEditingController();
  final discount = TextEditingController();
  double taxRatePercent = 0;

  double get parsedQuantity => double.tryParse(quantity.text.trim()) ?? 1;

  double get parsedUnitPrice => double.tryParse(unitPrice.text.trim()) ?? 0;

  double get parsedDiscount => double.tryParse(discount.text.trim()) ?? 0;

  double get lineTotal {
    final gross = parsedQuantity * parsedUnitPrice;
    final net = gross - parsedDiscount;
    return net < 0 ? 0 : net;
  }

  double get lineTax => lineTotal * taxRatePercent / 100;

  void dispose() {
    description.dispose();
    quantity.dispose();
    unitPrice.dispose();
    discount.dispose();
  }
}

class _InitialPaymentEntry {
  _InitialPaymentEntry({
    this.method = 'Bank Transfer',
    String? amountText,
    String? referenceText,
  })  : amountController = TextEditingController(text: amountText ?? ''),
        referenceController = TextEditingController(text: referenceText ?? '');

  String method;
  double? baseAmount;
  final TextEditingController amountController;
  final TextEditingController referenceController;

  double get amount => double.tryParse(amountController.text.trim()) ?? 0;
  String? get reference {
    final t = referenceController.text.trim();
    return t.isEmpty ? null : t;
  }

  void dispose() {
    amountController.dispose();
    referenceController.dispose();
  }
}

class _LineCard extends StatelessWidget {
  const _LineCard({
    required this.index,
    required this.inputs,
    required this.currency,
    required this.unitsOfMeasure,
    required this.canRemove,
    required this.isSwahili,
    required this.onChanged,
    required this.onUnitPriceChanged,
    required this.onPickCatalog,
    required this.onRemove,
  });

  final int index;
  final _LineInputs inputs;
  final String currency;
  final List<String> unitsOfMeasure;
  final bool canRemove;
  final bool isSwahili;
  final VoidCallback onChanged;
  final VoidCallback onUnitPriceChanged;
  final VoidCallback onPickCatalog;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final loc = context.loc;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textPrimary = AppColors.resolveTextPrimary(context);
    final cardBg = AppColors.resolveCardBackground(context);

    return Card(
      elevation: isDark ? 0 : 0.5,
      color: cardBg,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: AppColors.resolveBorder(context)),
      ),
      margin: const EdgeInsets.only(bottom: 10),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          children: [
            Row(
              children: [
                Container(
                  width: 24,
                  height: 24,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: isDark
                        ? const Color(0xFF334155)
                        : Theme.of(context)
                            .colorScheme
                            .primary
                            .withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    '${index + 1}',
                    style: TextStyle(
                      color: isDark
                          ? const Color(0xFFE2E8F0)
                          : Theme.of(context).colorScheme.primary,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: TextField(
                    controller: inputs.description,
                    onChanged: (_) => onChanged(),
                    style: TextStyle(
                      color: textPrimary,
                      fontWeight: FontWeight.w500,
                    ),
                    decoration: InputDecoration(
                      labelText: loc.invoiceLineDescription,
                      suffixIcon: IconButton(
                        icon: const Icon(Icons.inventory_2_outlined, size: 18),
                        tooltip: isSwahili
                            ? 'Chagua kutoka katalogi'
                            : 'Pick from catalog',
                        onPressed: onPickCatalog,
                      ),
                    ),
                  ),
                ),
                if (canRemove)
                  IconButton(
                    icon: Icon(
                      Icons.close,
                      color: AppColors.resolveTextSecondary(context),
                    ),
                    tooltip: loc.invoiceRemoveLine,
                    onPressed: onRemove,
                  ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  flex: 2,
                  child: DropdownButtonFormField<String>(
                    initialValue: unitsOfMeasure.contains(inputs.unitOfMeasure)
                        ? inputs.unitOfMeasure
                        : unitsOfMeasure.first,
                    isExpanded: true,
                    dropdownColor: cardBg,
                    style: TextStyle(
                      color: textPrimary,
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                    ),
                    decoration: InputDecoration(
                      labelText: isSwahili ? 'Kipimo' : 'Unit',
                    ),
                    items: [
                      for (final u in unitsOfMeasure)
                        DropdownMenuItem(
                          value: u,
                          child: Text(u, style: TextStyle(color: textPrimary)),
                        ),
                    ],
                    onChanged: (val) {
                      if (val != null) {
                        inputs.unitOfMeasure = val;
                        onChanged();
                      }
                    },
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  flex: 2,
                  child: TextField(
                    controller: inputs.quantity,
                    onChanged: (_) => onChanged(),
                    style: TextStyle(
                      color: textPrimary,
                      fontWeight: FontWeight.w500,
                    ),
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    decoration:
                        InputDecoration(labelText: loc.invoiceLineQuantity),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  flex: 3,
                  child: TextField(
                    controller: inputs.unitPrice,
                    onChanged: (_) => onUnitPriceChanged(),
                    style: TextStyle(
                      color: textPrimary,
                      fontWeight: FontWeight.w500,
                    ),
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    decoration: InputDecoration(
                      labelText: '${loc.invoiceLineUnitPrice} ($currency)',
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Align(
              alignment: Alignment.centerRight,
              child: Text(
                '${isSwahili ? "Jumla ya Mstari" : "Line Total"}: ${formatMoney(inputs.lineTotal, symbol: currency)}',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: textPrimary,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CatalogPickerSheet extends StatefulWidget {
  const _CatalogPickerSheet({
    required this.products,
    required this.prices,
    required this.nativeCurrencyPrices,
    required this.currency,
    required this.baseCurrency,
    required this.exchangeRate,
  });

  final List<Product> products;
  final Map<String, double> prices;
  final Map<String, double> nativeCurrencyPrices;
  final String currency;
  final String baseCurrency;
  final double exchangeRate;

  @override
  State<_CatalogPickerSheet> createState() => _CatalogPickerSheetState();
}

class _CatalogPickerSheetState extends State<_CatalogPickerSheet> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final isSw = Localizations.localeOf(context).languageCode == 'sw';
    final textPrimary = AppColors.resolveTextPrimary(context);
    final textSecondary = AppColors.resolveTextSecondary(context);
    final filtered = _query.isEmpty
        ? widget.products
        : widget.products
            .where(
              (p) =>
                  p.name.toLowerCase().contains(_query) ||
                  (p.sku?.toLowerCase().contains(_query) ?? false),
            )
            .toList();

    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.65,
      maxChildSize: 0.9,
      minChildSize: 0.4,
      builder: (context, scrollController) {
        return Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                isSw ? 'Chagua Bidhaa au Huduma' : 'Select Product or Service',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: textPrimary,
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                autofocus: true,
                style: TextStyle(
                  color: textPrimary,
                  fontWeight: FontWeight.w500,
                ),
                onChanged: (v) =>
                    setState(() => _query = v.trim().toLowerCase()),
                decoration: InputDecoration(
                  hintText: isSw ? 'Tafuta bidhaa...' : 'Search catalog...',
                  prefixIcon: const Icon(Icons.search),
                ),
              ),
              const SizedBox(height: 10),
              Expanded(
                child: filtered.isEmpty
                    ? Center(
                        child: Text(
                          isSw
                              ? 'Hakuna bidhaa iliyopatikana.'
                              : 'No matching products found.',
                          style: TextStyle(color: textSecondary),
                        ),
                      )
                    : ListView.separated(
                        controller: scrollController,
                        itemCount: filtered.length,
                        separatorBuilder: (_, __) => const Divider(height: 1),
                        itemBuilder: (context, index) {
                          final product = filtered[index];
                          final basePrice = widget.prices[product.id] ??
                              product.costPrice ??
                              0;
                          final nativePrice =
                              widget.nativeCurrencyPrices[product.id];
                          final isConverted = nativePrice == null &&
                              widget.currency != widget.baseCurrency &&
                              basePrice > 0 &&
                              widget.exchangeRate > 0;
                          final displayPrice =
                              (nativePrice != null && nativePrice > 0)
                                  ? nativePrice
                                  : (isConverted
                                      ? roundToCurrency(
                                          basePrice / widget.exchangeRate,
                                          widget.currency,
                                        )
                                      : basePrice);

                          final subtitleParts = <String>[
                            if (product.sku != null) 'SKU: ${product.sku}',
                            if (isConverted)
                              context.loc.invoiceConvertedFromBase(
                                formatMoney(
                                  basePrice,
                                  symbol: widget.baseCurrency,
                                ),
                              ),
                          ];

                          return ListTile(
                            title: Text(
                              product.name,
                              style: TextStyle(
                                fontWeight: FontWeight.w600,
                                color: textPrimary,
                              ),
                            ),
                            subtitle: subtitleParts.isNotEmpty
                                ? Text(
                                    subtitleParts.join(' • '),
                                    style: TextStyle(color: textSecondary),
                                  )
                                : null,
                            trailing: Text(
                              formatMoney(
                                displayPrice,
                                symbol: widget.currency,
                              ),
                              style: TextStyle(
                                fontWeight: FontWeight.w700,
                                color: textPrimary,
                              ),
                            ),
                            onTap: () => Navigator.of(context).pop(product),
                          );
                        },
                      ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _WizardStepper extends StatelessWidget {
  const _WizardStepper({
    required this.step,
    required this.isSwahili,
    required this.onTap,
  });

  final int step;
  final bool isSwahili;
  final ValueChanged<int> onTap;

  @override
  Widget build(BuildContext context) {
    final labels = isSwahili
        ? const ['Mteja', 'Bidhaa', 'Malipo', 'Kagua']
        : const ['Customer', 'Items', 'Payment', 'Review'];
    final primary = Theme.of(context).colorScheme.primary;
    return Row(
      children: [
        for (var i = 0; i < labels.length; i++) ...[
          Expanded(
            child: InkWell(
              onTap: () => onTap(i),
              child: Column(
                children: [
                  CircleAvatar(
                    radius: 13,
                    backgroundColor:
                        i <= step ? primary : AppColors.resolveBorder(context),
                    child: i < step
                        ? const Icon(Icons.check, size: 16, color: Colors.white)
                        : Text(
                            '${i + 1}',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: i <= step
                                  ? Colors.white
                                  : AppColors.resolveTextSecondary(context),
                            ),
                          ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    labels[i],
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: i == step ? FontWeight.w700 : FontWeight.w500,
                      color: i == step
                          ? primary
                          : AppColors.resolveTextSecondary(context),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class _SenderChip extends StatelessWidget {
  const _SenderChip({required this.organization, required this.isSwahili});

  final Organization organization;
  final bool isSwahili;

  @override
  Widget build(BuildContext context) {
    final name = (organization.name != null && organization.name!.isNotEmpty)
        ? organization.name!
        : (isSwahili ? 'Biashara Yako' : 'Your Business');
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: isDark
            ? const Color(0xFF1E293B)
            : AppColors.primaryContainer.withValues(alpha: 0.35),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.resolveBorder(context)),
      ),
      child: Row(
        children: [
          Icon(
            Icons.storefront_outlined,
            size: 18,
            color: isDark ? const Color(0xFF93C5FD) : AppColors.primary,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              '${isSwahili ? 'Kutoka' : 'From'}: $name',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: AppColors.resolveTextPrimary(context),
              ),
            ),
          ),
          Icon(
            Icons.lock_outline,
            size: 16,
            color: AppColors.resolveTextTertiary(context),
          ),
        ],
      ),
    );
  }
}

class _SenderInfoCard extends StatelessWidget {
  const _SenderInfoCard({
    required this.isSwahili,
    required this.organization,
    required this.onOpenProfile,
  });

  final bool isSwahili;
  final Organization? organization;
  final VoidCallback onOpenProfile;

  @override
  Widget build(BuildContext context) {
    final org = organization;
    final hasBank = org != null &&
        ((org.bankName?.trim().isNotEmpty ?? false) ||
            (org.mobileMoneyDetails?.trim().isNotEmpty ?? false) ||
            org.paymentAccounts.isNotEmpty);
    final hasName = org != null && (org.name?.trim().isNotEmpty ?? false);
    final complete = hasBank && hasName;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Card(
      elevation: isDark ? 0 : 0.5,
      color: AppColors.resolveCardBackground(context),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: AppColors.resolveBorder(context)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            Icon(
              complete ? Icons.verified_outlined : Icons.info_outline,
              color: complete ? AppColors.success : AppColors.error,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                complete
                    ? (isSwahili
                        ? 'Benki, masharti na sahihi vinatoka kwenye Wasifu wa Kampuni.'
                        : 'Bank, terms and signatory come from your Company Profile.')
                    : (isSwahili
                        ? 'Wasifu wa kampuni haujakamilika. Ongeza benki / Lipa Namba ili ionekane kwenye ankara.'
                        : 'Company Profile is incomplete. Add bank / mobile money so it shows on invoices.'),
                style: TextStyle(
                  fontSize: 12.5,
                  color: AppColors.resolveTextPrimary(context),
                ),
              ),
            ),
            TextButton(
              onPressed: onOpenProfile,
              child: Text(isSwahili ? 'Hariri' : 'Edit'),
            ),
          ],
        ),
      ),
    );
  }
}

class _ReviewCard extends StatelessWidget {
  const _ReviewCard({
    required this.isSwahili,
    required this.organization,
    required this.draftInvoice,
    required this.onEditCustomer,
    required this.onEditItems,
    required this.onEditPayment,
    required this.onConfigureBranding,
  });

  final bool isSwahili;
  final Organization organization;
  final CustomerInvoice draftInvoice;
  final VoidCallback onEditCustomer;
  final VoidCallback onEditItems;
  final VoidCallback onEditPayment;
  final VoidCallback onConfigureBranding;

  @override
  Widget build(BuildContext context) {
    final textPrimary = AppColors.resolveTextPrimary(context);
    final textSecondary = AppColors.resolveTextSecondary(context);
    final cardBg = AppColors.resolveCardBackground(context);
    final borderColor = AppColors.resolveBorder(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Card(
          elevation: isDark ? 0 : 0.5,
          color: cardBg,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
            side: BorderSide(color: borderColor),
          ),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(
                      Icons.visibility_outlined,
                      size: 18,
                      color: AppColors.primary,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        isSwahili
                            ? 'Mwonekano wa Ankara (Hakikisha taarifa za mpokeaji na bidhaa kabla ya kuhifadhi)'
                            : 'Live Invoice Preview (Verify receiver and item details before saving)',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: textPrimary,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    OutlinedButton.icon(
                      onPressed: onEditCustomer,
                      icon: const Icon(Icons.person_outline, size: 16),
                      label: Text(
                        isSwahili ? 'Hariri Mpokeaji' : 'Edit Receiver',
                        style: const TextStyle(fontSize: 12),
                      ),
                    ),
                    OutlinedButton.icon(
                      onPressed: onEditItems,
                      icon: const Icon(
                        Icons.format_list_numbered_outlined,
                        size: 16,
                      ),
                      label: Text(
                        isSwahili ? 'Hariri Bidhaa' : 'Edit Items',
                        style: const TextStyle(fontSize: 12),
                      ),
                    ),
                    OutlinedButton.icon(
                      onPressed: onEditPayment,
                      icon: const Icon(Icons.payments_outlined, size: 16),
                      label: Text(
                        isSwahili ? 'Hariri Malipo' : 'Edit Payment',
                        style: const TextStyle(fontSize: 12),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  isSwahili
                      ? 'Namba rasmi ya ankara itatolewa punde utakapobonyeza Hifadhi Ankara.'
                      : 'The official sequential invoice number will be assigned when you tap Save Invoice.',
                  style: TextStyle(fontSize: 11, color: textSecondary),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        InvoiceA4PreviewCard(
          invoice: draftInvoice,
          organization: organization,
          isSwahili: isSwahili,
          onConfigureBranding: onConfigureBranding,
        ),
      ],
    );
  }
}
