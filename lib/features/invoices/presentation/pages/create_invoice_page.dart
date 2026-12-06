import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:uuid/uuid.dart';

import '../../../../app/providers.dart';
import '../../../../app/router.dart';
import '../../../../l10n/loc.dart';
import '../../../../shared/design_system/app_colors.dart';
import '../../../../shared/format/money.dart';
import '../../../../shared/widgets/responsive_layout_builder.dart';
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
    'Bags',
    'Kg',
    'Hours',
    'Days',
    'Trips',
    'Boxes',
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
  bool _showExtraCustomerFields = false;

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

  /// Active Finish-step checklist accordion panel: `'discount'`, `'deposit'`, `'notes'`.
  String? _activeChecklistPanel;

  int _step = 0;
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

  bool get _hasBuyer => _customerNameController.text.trim().isNotEmpty;

  bool get _hasValidItems =>
      _lines.any((line) => line.description.text.trim().isNotEmpty);

  bool get _canContinue {
    switch (_step) {
      case 0:
        return _hasBuyer;
      case 1:
        return _hasValidItems;
      default:
        return true;
    }
  }

  bool get _canSave => !_saving && _hasBuyer && _hasValidItems;

  void _onSelectCustomer(
    String? id,
    List<Map<String, dynamic>> customerItems,
  ) {
    setState(() {
      _customerId = id;
      if (id == null) {
        _customerNameController.clear();
        _customerPhoneController.clear();
        _customerEmailController.clear();
        _customerTinController.clear();
        _customerAddressController.clear();
        return;
      }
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

  void _onDocumentTitleChanged(String docTitle) {
    setState(() {
      _documentTitle = docTitle;
      final orgState = ref.read(settingsControllerProvider);
      final vatRate = (orgState is SettingsLoaded &&
              orgState.organization.defaultVatRate > 0)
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
        description: line.combinedDescription,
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

  Future<void> _openCurrencyPickerSheet(bool isSw) async {
    final customController = TextEditingController();
    final availableCodes = <String>[
      for (final preset in CurrencyRegistry.presets) preset.code,
      ..._customCurrencies,
    ];
    try {
      final chosen = await showModalBottomSheet<String>(
        context: context,
        isScrollControlled: true,
        backgroundColor: AppColors.resolveCardBackground(context),
        builder: (sheetCtx) {
          final bottomInset = MediaQuery.of(sheetCtx).viewInsets.bottom;
          return SafeArea(
            child: Padding(
              padding: EdgeInsets.fromLTRB(16, 12, 16, 16 + bottomInset),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: AppColors.resolveBorder(sheetCtx),
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    isSw ? 'Chagua Sarafu (Aina ya Pesa)' : 'Choose Money Type',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: AppColors.resolveTextPrimary(sheetCtx),
                    ),
                  ),
                  const SizedBox(height: 10),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxHeight: 280),
                    child: ListView.separated(
                      shrinkWrap: true,
                      itemCount: availableCodes.length,
                      separatorBuilder: (_, __) => const Divider(height: 1),
                      itemBuilder: (_, idx) {
                        final code = availableCodes[idx];
                        final info = CurrencyRegistry.find(code);
                        final selected = code == _currency;
                        return ListTile(
                          dense: true,
                          title: Text(
                            CurrencyRegistry.isKnownCode(code)
                                ? '${info.code} — ${isSw ? info.nameSw : info.nameEn}'
                                : info.code,
                            style: TextStyle(
                              fontWeight:
                                  selected ? FontWeight.w800 : FontWeight.w600,
                              color: AppColors.resolveTextPrimary(sheetCtx),
                            ),
                          ),
                          trailing: selected
                              ? const Icon(Icons.check_circle,
                                  color: AppColors.primary, size: 18)
                              : null,
                          onTap: () => Navigator.of(sheetCtx).pop(code),
                        );
                      },
                    ),
                  ),
                  const Divider(height: 20),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: customController,
                          maxLength: 3,
                          textCapitalization: TextCapitalization.characters,
                          decoration: InputDecoration(
                            counterText: '',
                            isDense: true,
                            labelText: isSw
                                ? 'Msimbo Mwingine (mf. INR, CAD)'
                                : 'Other ISO Code (e.g. INR, CAD)',
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      FilledButton(
                        onPressed: () {
                          final code =
                              customController.text.trim().toUpperCase();
                          if (RegExp(r'^[A-Z]{3}$').hasMatch(code)) {
                            Navigator.of(sheetCtx).pop(code);
                          }
                        },
                        child: Text(isSw ? 'Tumia' : 'Use'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          );
        },
      );
      if (chosen != null && mounted) {
        if (!CurrencyRegistry.isKnownCode(chosen) &&
            !_customCurrencies.contains(chosen)) {
          _customCurrencies.add(chosen);
        }
        await _onCurrencySelected(chosen);
      }
    } finally {
      customController.dispose();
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
          title: Text(
            isSw ? 'Tengeneza Ankara' : loc.invoiceNewTitle,
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
          actions: [
            Padding(
              padding: const EdgeInsets.only(right: 4),
              child: PopupMenuButton<String>(
                initialValue: _documentTitle,
                tooltip: isSw ? 'Aina ya Ankara' : 'Invoice Type',
                onSelected: _onDocumentTitleChanged,
                itemBuilder: (_) => [
                  for (final title in _documentTitles)
                    PopupMenuItem<String>(
                      value: title,
                      child: Row(
                        children: [
                          if (_documentTitle == title)
                            const Icon(Icons.check,
                                size: 16, color: AppColors.primary)
                          else
                            const SizedBox(width: 16),
                          const SizedBox(width: 8),
                          Text(_friendlyDocTitle(title, isSw)),
                        ],
                      ),
                    ),
                ],
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: AppColors.resolveSurfaceSecondary(context),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: borderColor),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        _shortDocTitle(_documentTitle, isSw),
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: textPrimary,
                        ),
                      ),
                      const SizedBox(width: 2),
                      Icon(Icons.arrow_drop_down, size: 18, color: textPrimary),
                    ],
                  ),
                ),
              ),
            ),
            IconButton(
              onPressed: () async {
                await showInvoiceBrandingSheet(context);
                if (mounted) {
                  setState(() => _prefilledFromOrg = false);
                }
              },
              icon: const Icon(Icons.palette_outlined, size: 20),
              tooltip: isSw ? 'Nembo & Benki' : 'Logo & Bank',
            ),
          ],
        ),
        body: WaveBackground(
          child: Column(
            children: [
              // Visual 3-Step Fintech Bar
              Container(
                width: double.infinity,
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                decoration: BoxDecoration(
                  color: cardBg,
                  border: Border(bottom: BorderSide(color: borderColor)),
                ),
                child: _FintechStepper(
                  step: _step,
                  isSwahili: isSw,
                  hasBuyer: _hasBuyer,
                  hasItems: _hasValidItems,
                  onTap: (target) {
                    if (target == 0 ||
                        (target == 1 && _hasBuyer) ||
                        (target == 2 && _hasBuyer && _hasValidItems)) {
                      setState(() => _step = target);
                    }
                  },
                ),
              ),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
                  children: [
                    if (_step == 0)
                      _buildBuyerStage(
                        context: context,
                        isSw: isSw,
                        isDark: isDark,
                        cardBg: cardBg,
                        borderColor: borderColor,
                        textPrimary: textPrimary,
                        textSecondary: textSecondary,
                        org: org,
                        customerItems: customerItems,
                        customerIds: customerIds,
                      ),
                    if (_step == 1)
                      _buildItemsStage(
                        context: context,
                        isSw: isSw,
                        isDark: isDark,
                        cardBg: cardBg,
                        borderColor: borderColor,
                        textPrimary: textPrimary,
                        textSecondary: textSecondary,
                      ),
                    if (_step == 2)
                      _buildFinishStage(
                        context: context,
                        isSw: isSw,
                        isDark: isDark,
                        cardBg: cardBg,
                        borderColor: borderColor,
                        textPrimary: textPrimary,
                        textSecondary: textSecondary,
                        org: org,
                      ),
                    if (_error != null) ...[
                      const SizedBox(height: 12),
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: AppColors.error.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: AppColors.error.withValues(alpha: 0.4),
                          ),
                        ),
                        child: Text(
                          _error!,
                          style: const TextStyle(
                            color: AppColors.error,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
        bottomNavigationBar: _buildBottomActionBar(
          context: context,
          isSw: isSw,
          isDark: isDark,
          cardBg: cardBg,
          borderColor: borderColor,
          textPrimary: textPrimary,
          textSecondary: textSecondary,
        ),
      ),
    );
  }

  Widget _buildBuyerStage({
    required BuildContext context,
    required bool isSw,
    required bool isDark,
    required Color cardBg,
    required Color borderColor,
    required Color textPrimary,
    required Color textSecondary,
    required Organization? org,
    required List<Map<String, dynamic>> customerItems,
    required Map<String, String> customerIds,
  }) {
    final loc = context.loc;
    final isTax = _documentTitle == 'TAX INVOICE';
    final recentCustomers = customerItems
        .where((c) =>
            c['id'] is String &&
            ((c['name'] as String?) ?? '').trim().isNotEmpty)
        .take(4)
        .toList(growable: false);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (org != null) ...[
          _SellerReadinessBanner(
            isSwahili: isSw,
            organization: org,
            onEdit: () async {
              await showInvoiceBrandingSheet(context);
              if (mounted) setState(() => _prefilledFromOrg = false);
            },
          ),
          const SizedBox(height: 12),
        ],

        // Buyer Card ("Who is buying from you?")
        Card(
          elevation: isDark ? 0 : 0.5,
          color: cardBg,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(color: borderColor),
          ),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  isSw ? 'Unamdai nani?' : 'Who is buying from you?',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: textPrimary,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  isSw
                      ? 'Bonyeza mteja wa zamani hapa chini, au andika jina jipya.'
                      : 'Tap a saved buyer below, or type a new name.',
                  style: TextStyle(fontSize: 12.5, color: textSecondary),
                ),
                if (recentCustomers.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      ChoiceChip(
                        label: Text(isSw ? '+ Mteja Mpya' : '+ New Buyer'),
                        selected: _customerId == null,
                        selectedColor: AppColors.primaryContainer,
                        backgroundColor:
                            AppColors.resolveSurfaceSecondary(context),
                        side: BorderSide(
                          color: _customerId == null
                              ? AppColors.primary
                              : borderColor,
                        ),
                        labelStyle: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: _customerId == null
                              ? AppColors.primary
                              : textPrimary,
                        ),
                        onSelected: (_) =>
                            _onSelectCustomer(null, customerItems),
                      ),
                      for (final cust in recentCustomers)
                        ChoiceChip(
                          label: Text(
                            ((cust['name'] as String?) ?? '').trim(),
                          ),
                          selected: _customerId == cust['id'],
                          selectedColor: AppColors.primaryContainer,
                          backgroundColor:
                              AppColors.resolveSurfaceSecondary(context),
                          side: BorderSide(
                            color: _customerId == cust['id']
                                ? AppColors.primary
                                : borderColor,
                          ),
                          labelStyle: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            color: _customerId == cust['id']
                                ? AppColors.primary
                                : textPrimary,
                          ),
                          onSelected: (_) => _onSelectCustomer(
                            cust['id'] as String,
                            customerItems,
                          ),
                        ),
                    ],
                  ),
                ],
                if (customerIds.length > 4) ...[
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    key: ValueKey('cust_$_customerId'),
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
                          ? 'Au tafuta kwenye wateja wote (${customerIds.length})'
                          : 'Or choose from all saved buyers (${customerIds.length})',
                      prefixIcon:
                          const Icon(Icons.people_alt_outlined, size: 18),
                    ),
                    items: [
                      DropdownMenuItem<String>(
                        value: null,
                        child: Text(
                          isSw ? 'Mteja Mpya' : 'New Buyer',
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
                    onChanged: (val) => _onSelectCustomer(val, customerItems),
                  ),
                ],
                const SizedBox(height: 14),
                TextField(
                  controller: _customerNameController,
                  onChanged: (val) {
                    final selectedName =
                        _customerId != null ? customerIds[_customerId] : null;
                    setState(() {
                      if (selectedName != null &&
                          val.trim() != selectedName.trim()) {
                        _customerId = null;
                      }
                    });
                  },
                  style: TextStyle(
                    color: textPrimary,
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                  ),
                  decoration: InputDecoration(
                    labelText: isSw
                        ? 'Jina la Mteja au Kampuni *'
                        : 'Buyer or Company Name *',
                    hintText: isSw
                        ? 'mf. Duka la Mama Asha au Acme Ltd'
                        : 'e.g. Mama Asha Shop or Acme Ltd',
                    prefixIcon: const Icon(Icons.person_outline, size: 20),
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _customerPhoneController,
                        keyboardType: TextInputType.phone,
                        onChanged: (_) => setState(() {}),
                        style: TextStyle(
                          color: textPrimary,
                          fontWeight: FontWeight.w500,
                        ),
                        decoration: InputDecoration(
                          labelText: isSw ? 'Namba ya Simu' : 'Phone Number',
                          hintText: '+255...',
                          prefixIcon:
                              const Icon(Icons.phone_outlined, size: 18),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextField(
                        controller: _customerAddressController,
                        onChanged: (_) => setState(() {}),
                        style: TextStyle(
                          color: textPrimary,
                          fontWeight: FontWeight.w500,
                        ),
                        decoration: InputDecoration(
                          labelText:
                              isSw ? 'Mahali / Anwani' : 'Location / Address',
                          hintText: isSw ? 'Kariakoo, Dar' : 'City / Street',
                          prefixIcon:
                              const Icon(Icons.location_on_outlined, size: 18),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                if (isTax || _showExtraCustomerFields) ...[
                  const Divider(height: 16),
                  if (isTax)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Text(
                        isSw
                            ? 'Taarifa za Kodi ya Mteja (Tax Invoice)'
                            : 'Tax Details for Receiver (Recommended for Tax Invoice)',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: AppColors.primary,
                        ),
                      ),
                    ),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _customerTinController,
                          onChanged: (_) => setState(() {}),
                          style: TextStyle(
                            color: textPrimary,
                            fontWeight: FontWeight.w500,
                          ),
                          decoration: InputDecoration(
                            labelText: isSw ? 'TIN ya Mteja' : 'Buyer TIN',
                            hintText: '123-456-789',
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: TextField(
                          controller: _customerVrnController,
                          onChanged: (_) => setState(() {}),
                          style: TextStyle(
                            color: textPrimary,
                            fontWeight: FontWeight.w500,
                          ),
                          decoration: InputDecoration(
                            labelText: isSw ? 'VRN (VAT)' : 'Buyer VRN',
                            hintText: '40-123456-X',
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
                          controller: _customerEmailController,
                          keyboardType: TextInputType.emailAddress,
                          onChanged: (_) => setState(() {}),
                          style: TextStyle(
                            color: textPrimary,
                            fontWeight: FontWeight.w500,
                          ),
                          decoration: InputDecoration(
                            labelText:
                                isSw ? 'Barua Pepe (Email)' : 'Buyer Email',
                            hintText: 'client@company.com',
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: TextField(
                          controller: _customerAttentionController,
                          onChanged: (_) => setState(() {}),
                          style: TextStyle(
                            color: textPrimary,
                            fontWeight: FontWeight.w500,
                          ),
                          decoration: InputDecoration(
                            labelText:
                                isSw ? 'Mhusika (Attn)' : 'Contact Person',
                            hintText: isSw ? 'Meneja' : 'e.g. Manager',
                          ),
                        ),
                      ),
                    ],
                  ),
                ] else
                  TextButton.icon(
                    onPressed: () =>
                        setState(() => _showExtraCustomerFields = true),
                    icon: const Icon(Icons.add, size: 16),
                    label: Text(
                      isSw
                          ? 'Ongeza TIN / VRN / Email (Hiari)'
                          : 'Add TIN / VRN / Email (Optional)',
                    ),
                  ),
              ],
            ),
          ),
        ),

        const SizedBox(height: 12),

        // Payment Deadline & Reference Card ("When should they pay?")
        Card(
          elevation: isDark ? 0 : 0.5,
          color: cardBg,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(color: borderColor),
          ),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  isSw ? 'Atalipa lini?' : 'When should they pay?',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: textPrimary,
                  ),
                ),
                const SizedBox(height: 10),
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
                        onSelected: (_) => _applyPaymentTermPreset(term, days),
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
                          labelText: isSw ? 'Tarehe ya Leo' : 'Issue Date',
                          prefixIcon:
                              const Icon(Icons.calendar_today, size: 18),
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
                          labelText:
                              isSw ? 'Tarehe ya Mwisho' : loc.invoiceDueDate,
                          hintText: 'YYYY-MM-DD',
                          prefixIcon:
                              const Icon(Icons.event_outlined, size: 18),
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
                        ? 'Namba ya Oda / Kumbukumbu (Hiari)'
                        : 'PO / Reference Number (Optional)',
                    hintText: isSw ? 'mf. LPO #42' : 'e.g. PO-2026-089',
                    prefixIcon: const Icon(Icons.tag, size: 18),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildItemsStage({
    required BuildContext context,
    required bool isSw,
    required bool isDark,
    required Color cardBg,
    required Color borderColor,
    required Color textPrimary,
    required Color textSecondary,
  }) {
    final quickCurrencies = <String>[
      'TZS',
      'USD',
      'KES',
      'EUR',
      if (!{'TZS', 'USD', 'KES', 'EUR'}.contains(_currency)) _currency,
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Friendly Items + Currency Header Card
        Card(
          elevation: isDark ? 0 : 0.5,
          color: cardBg,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(color: borderColor),
          ),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  isSw
                      ? 'Unauza bidhaa au huduma gani?'
                      : 'What are you selling?',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: textPrimary,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  isSw
                      ? 'Andika bidhaa au huduma yako yoyote hapa chini, au chagua kwenye orodha yako.'
                      : 'Type any item or service yourself below, or pick from your saved list.',
                  style: TextStyle(fontSize: 12.5, color: textSecondary),
                ),
                const SizedBox(height: 12),
                Text(
                  isSw ? 'Sarafu (Aina ya Pesa)' : 'Money Type (Currency)',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: textSecondary,
                  ),
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    for (final code in quickCurrencies)
                      ChoiceChip(
                        label: Text(code),
                        selected: _currency == code,
                        selectedColor: AppColors.primaryContainer,
                        backgroundColor:
                            AppColors.resolveSurfaceSecondary(context),
                        side: BorderSide(
                          color: _currency == code
                              ? AppColors.primary
                              : borderColor,
                        ),
                        labelStyle: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: _currency == code
                              ? AppColors.primary
                              : textPrimary,
                        ),
                        onSelected: (_) => _onCurrencySelected(code),
                      ),
                    ActionChip(
                      avatar: const Icon(Icons.add, size: 16),
                      label: Text(isSw ? 'Nyingine' : 'More'),
                      backgroundColor:
                          AppColors.resolveSurfaceSecondary(context),
                      side: BorderSide(color: borderColor),
                      onPressed: () => _openCurrencyPickerSheet(isSw),
                    ),
                  ],
                ),
                if (_currency != _baseCurrency) ...[
                  const SizedBox(height: 12),
                  _buildExchangeRateField(
                    context: context,
                    isSw: isSw,
                    textPrimary: textPrimary,
                    textSecondary: textSecondary,
                  ),
                ],
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),

        // Item Cards
        for (var i = 0; i < _lines.length; i++)
          _FintechLineCard(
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
            onQuantityDelta: (delta) {
              setState(() {
                final next =
                    (_lines[i].parsedQuantity + delta).clamp(1.0, 999999.0);
                _lines[i].quantity.text = next % 1 == 0
                    ? next.toInt().toString()
                    : next.toStringAsFixed(2);
              });
            },
            onPickCatalog: () => _pickProductForLine(_lines[i]),
            onRemove: () {
              setState(() {
                final removed = _lines.removeAt(i);
                removed.dispose();
              });
            },
          ),

        // Action buttons positioned BELOW the last item added
        const SizedBox(height: 4),
        Row(
          children: [
            Expanded(
              child: SizedBox(
                height: 48,
                child: FilledButton.icon(
                  onPressed: () {
                    final orgState = ref.read(settingsControllerProvider);
                    final vatRate = (orgState is SettingsLoaded &&
                            orgState.organization.defaultVatRate > 0)
                        ? orgState.organization.defaultVatRate
                        : 18.0;
                    final added = _LineInputs()
                      ..taxRatePercent =
                          _documentTitle == 'TAX INVOICE' ? vatRate : 0;
                    setState(() => _lines.add(added));
                  },
                  icon: const Icon(Icons.add, size: 18),
                  label: Text(
                    isSw ? 'Ongeza Bidhaa' : 'Add Item',
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: SizedBox(
                height: 48,
                child: OutlinedButton.icon(
                  onPressed: _pickFromCatalogForNewLine,
                  icon: const Icon(Icons.inventory_2_outlined, size: 18),
                  label: Text(
                    isSw ? 'Chagua Orodha' : 'Pick Saved',
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),

        // Running Total Summary Box
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          decoration: BoxDecoration(
            color: cardBg,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: borderColor),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Flexible(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      isSw ? 'Jumla Mpaka Sasa' : 'Total So Far',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: textSecondary,
                      ),
                    ),
                    if (_totalTax > 0)
                      Text(
                        isSw
                            ? 'Inajumuisha VAT (${formatMoney(_totalTax, symbol: _currency)})'
                            : 'Includes VAT (${formatMoney(_totalTax, symbol: _currency)})',
                        style: const TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          color: Color(0xFF2563EB),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Flexible(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      formatMoney(_totalAmount, symbol: _currency),
                      textAlign: TextAlign.right,
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: textPrimary,
                      ),
                    ),
                    if (_currency != _baseCurrency)
                      Text(
                        context.loc.invoiceBaseEquivalent(
                          formatMoney(
                            _totalAmount * _exchangeRate,
                            symbol: _baseCurrency,
                          ),
                        ),
                        textAlign: TextAlign.right,
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          color: textSecondary,
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildFinishStage({
    required BuildContext context,
    required bool isSw,
    required bool isDark,
    required Color cardBg,
    required Color borderColor,
    required Color textPrimary,
    required Color textSecondary,
    required Organization? org,
  }) {
    final loc = context.loc;
    final effectiveOrg = org ?? const Organization();
    final hasBank = ((effectiveOrg.bankName?.trim().isNotEmpty ?? false) ||
        (effectiveOrg.mobileMoneyDetails?.trim().isNotEmpty ?? false) ||
        effectiveOrg.paymentAccounts.isNotEmpty);

    final checklistColumn = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Hero Total Card
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: cardBg,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: borderColor),
          ),
          child: Column(
            children: [
              Text(
                isSw
                    ? 'Kagua Kisha Hifadhi Ankara'
                    : 'Check Everything & Create',
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: AppColors.primary,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                formatMoney(_totalAmount, symbol: _currency),
                style: TextStyle(
                  fontSize: 26,
                  fontWeight: FontWeight.w900,
                  color: textPrimary,
                ),
              ),
              if (_currency != _baseCurrency) ...[
                const SizedBox(height: 2),
                Text(
                  '${loc.invoiceBaseEquivalent(formatMoney(_totalAmount * _exchangeRate, symbol: _baseCurrency))} • 1 $_currency = ${ExchangeRateService.formatRateDisplay(_exchangeRate)} $_baseCurrency',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: textSecondary,
                  ),
                ),
              ],
              if (_initialPaid > 0) ...[
                const SizedBox(height: 8),
                Wrap(
                  spacing: 14,
                  children: [
                    Text(
                      '${isSw ? "Amelipa Sasa" : "Paid Now"}: ${formatMoney(_initialPaid, symbol: _currency)}',
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: AppColors.success,
                      ),
                    ),
                    Text(
                      '${isSw ? "Salio Lililobaki" : "Balance Left"}: ${formatMoney(_balanceDue, symbol: _currency)}',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w800,
                        color: textPrimary,
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 12),

        // Non-Skippable Visual Pre-Issue Checklist
        Card(
          elevation: isDark ? 0 : 0.5,
          color: cardBg,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(color: borderColor),
          ),
          child: Column(
            children: [
              _ChecklistTile(
                isDone: _hasBuyer,
                title: isSw
                    ? 'Mteja: ${_customerNameController.text.trim()}'
                    : 'Buyer: ${_customerNameController.text.trim()}',
                subtitle: [
                  if (_customerPhoneController.text.trim().isNotEmpty)
                    _customerPhoneController.text.trim(),
                  _paymentTerms,
                  if (_referenceController.text.trim().isNotEmpty)
                    'Ref: ${_referenceController.text.trim()}',
                ].join(' • '),
                actionLabel: isSw ? 'Badili' : 'Edit',
                onTap: () => setState(() => _step = 0),
              ),
              const Divider(height: 1),
              _ChecklistTile(
                isDone: _hasValidItems,
                title: isSw
                    ? 'Bidhaa: ${_lines.where((l) => l.description.text.trim().isNotEmpty).length} ($_currency)'
                    : 'Items: ${_lines.where((l) => l.description.text.trim().isNotEmpty).length} ($_currency)',
                subtitle: _totalTax > 0
                    ? '${isSw ? "Jumla Ndogo" : "Subtotal"} ${formatMoney(_subtotal, symbol: _currency)} + VAT ${formatMoney(_totalTax, symbol: _currency)}'
                    : '${isSw ? "Jumla Ndogo" : "Subtotal"} ${formatMoney(_subtotal, symbol: _currency)}',
                actionLabel: isSw ? 'Badili' : 'Edit',
                onTap: () => setState(() => _step = 1),
              ),
              const Divider(height: 1),
              _ChecklistTile(
                isDone: _invoiceDiscount > 0,
                isOptional: true,
                title: _invoiceDiscount > 0
                    ? '${isSw ? "Punguzo" : "Discount"}: ${formatMoney(_invoiceDiscount, symbol: _currency)}'
                    : (isSw
                        ? 'Punguzo la Bei (Hiari)'
                        : 'Give Discount (Optional)'),
                subtitle: isSw
                    ? 'Punguza kiasi kwenye jumla ya ankara'
                    : 'Reduce total invoice price if agreed',
                actionLabel: _activeChecklistPanel == 'discount'
                    ? (isSw ? 'Funga' : 'Done')
                    : (isSw ? 'Weka' : 'Add'),
                onTap: () => setState(() {
                  _activeChecklistPanel =
                      _activeChecklistPanel == 'discount' ? null : 'discount';
                }),
              ),
              if (_activeChecklistPanel == 'discount')
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
                  child: TextField(
                    controller: _invoiceDiscountController,
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    onChanged: (_) {
                      _baseInvoiceDiscount = _invoiceDiscount * _exchangeRate;
                      setState(() {});
                    },
                    decoration: InputDecoration(
                      labelText: isSw
                          ? 'Kiasi cha Punguzo ($_currency)'
                          : 'Discount Amount ($_currency)',
                      prefixIcon: const Icon(Icons.discount_outlined, size: 18),
                    ),
                  ),
                ),
              const Divider(height: 1),
              _ChecklistTile(
                isDone: _initialPaid > 0,
                isOptional: true,
                title: _initialPaid > 0
                    ? '${isSw ? "Amelipa Sasa" : "Paid Now"}: ${formatMoney(_initialPaid, symbol: _currency)}'
                    : (isSw
                        ? 'Amelipa Kiasi Chochote Sasa? (Advance)'
                        : 'Customer Paid Part Now? (Deposit)'),
                subtitle: isSw
                    ? 'Rekodi malipo ya awali kama yapo'
                    : 'Record advance cash, M-Pesa, or bank payment',
                actionLabel: _activeChecklistPanel == 'deposit'
                    ? (isSw ? 'Funga' : 'Done')
                    : (isSw ? 'Weka' : 'Add'),
                onTap: () => setState(() {
                  if (_activeChecklistPanel == 'deposit') {
                    _activeChecklistPanel = null;
                  } else {
                    _hasInitialDeposit = true;
                    _activeChecklistPanel = 'deposit';
                  }
                }),
              ),
              if (_activeChecklistPanel == 'deposit')
                _buildDepositEditor(
                  context: context,
                  isSw: isSw,
                  cardBg: cardBg,
                  borderColor: borderColor,
                  textPrimary: textPrimary,
                ),
              const Divider(height: 1),
              _ChecklistTile(
                isDone: hasBank,
                isWarning: !hasBank,
                title: isSw
                    ? 'Maelekezo ya Malipo & Ujumbe'
                    : 'Payment Instructions & Note',
                subtitle: hasBank
                    ? (isSw
                        ? 'Benki / Lipa Namba & Ujumbe tayari'
                        : 'Bank / Mobile Money & Note ready')
                    : (isSw
                        ? 'Bonyeza kuweka Benki au Lipa Namba yako'
                        : 'Tap to add Bank or Mobile Money details'),
                actionLabel: _activeChecklistPanel == 'notes'
                    ? (isSw ? 'Funga' : 'Done')
                    : (isSw ? 'Kagua' : 'Review'),
                onTap: () => setState(() {
                  _activeChecklistPanel =
                      _activeChecklistPanel == 'notes' ? null : 'notes';
                }),
              ),
              if (_activeChecklistPanel == 'notes')
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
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
                      const SizedBox(height: 10),
                      TextField(
                        controller: _notesController,
                        maxLines: 2,
                        style: TextStyle(color: textPrimary),
                        decoration: InputDecoration(
                          labelText: loc.invoiceNotes,
                          hintText: isSw
                              ? 'Ujumbe wa ziada kwa mteja...'
                              : 'Optional thank-you or terms note...',
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ],
    );

    final previewWidget = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Text(
            isSw ? 'Mwonekano wa Ankara ya Mteja' : 'Customer Invoice Preview',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: textSecondary,
            ),
          ),
        ),
        InvoiceA4PreviewCard(
          invoice: _buildDraftPreviewInvoice(org),
          organization: effectiveOrg,
          isSwahili: isSw,
          onConfigureBranding: () async {
            await showInvoiceBrandingSheet(context);
            if (mounted) setState(() => _prefilledFromOrg = false);
          },
        ),
      ],
    );

    return ResponsiveLayoutBuilder(
      builder: (context, constraints, category) {
        if (category.isDesktop) {
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(flex: 6, child: checklistColumn),
              const SizedBox(width: 16),
              Expanded(flex: 5, child: previewWidget),
            ],
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            checklistColumn,
            const SizedBox(height: 16),
            previewWidget,
          ],
        );
      },
    );
  }

  Widget _buildDepositEditor({
    required BuildContext context,
    required bool isSw,
    required Color cardBg,
    required Color borderColor,
    required Color textPrimary,
  }) {
    final loc = context.loc;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SwitchListTile.adaptive(
            contentPadding: EdgeInsets.zero,
            title: Text(
              isSw ? 'Kuna Malipo ya Awali' : 'Include Initial Deposit',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: textPrimary,
              ),
            ),
            value: _hasInitialDeposit,
            onChanged: (val) => setState(() => _hasInitialDeposit = val),
          ),
          if (_hasInitialDeposit) ...[
            for (var i = 0; i < _initialPaymentEntries.length; i++) ...[
              Container(
                padding: const EdgeInsets.all(10),
                margin: const EdgeInsets.only(bottom: 8),
                decoration: BoxDecoration(
                  color: AppColors.resolveSurfaceSecondary(context),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: borderColor),
                ),
                child: Column(
                  children: [
                    Row(
                      children: [
                        Expanded(
                          flex: 3,
                          child: TextField(
                            controller:
                                _initialPaymentEntries[i].amountController,
                            keyboardType: const TextInputType.numberWithOptions(
                                decimal: true),
                            onChanged: (_) {
                              final entry = _initialPaymentEntries[i];
                              entry.baseAmount = entry.amount * _exchangeRate;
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
                            initialValue: _initialPaymentEntries[i].method,
                            isExpanded: true,
                            dropdownColor: cardBg,
                            decoration: InputDecoration(
                              labelText: loc.invoicePaymentMethod,
                              isDense: true,
                            ),
                            items: [
                              for (final method in _paymentMethods)
                                DropdownMenuItem(
                                  value: method,
                                  child: Text(method),
                                ),
                            ],
                            onChanged: (val) {
                              if (val != null) {
                                setState(() =>
                                    _initialPaymentEntries[i].method = val);
                              }
                            },
                          ),
                        ),
                        if (_initialPaymentEntries.length > 1)
                          IconButton(
                            icon: const Icon(Icons.close,
                                size: 16, color: AppColors.error),
                            onPressed: () {
                              setState(() {
                                final removed =
                                    _initialPaymentEntries.removeAt(i);
                                removed.dispose();
                              });
                            },
                          ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: _initialPaymentEntries[i].referenceController,
                      onChanged: (_) => setState(() {}),
                      decoration: InputDecoration(
                        labelText: loc.invoicePaymentReference,
                        hintText: isSw ? 'Namba ya muamala' : 'Tx / Receipt No',
                        isDense: true,
                      ),
                    ),
                  ],
                ),
              ),
            ],
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: () {
                  setState(() {
                    _initialPaymentEntries.add(
                      _InitialPaymentEntry(method: _paymentMethods.first),
                    );
                  });
                },
                icon: const Icon(Icons.add, size: 16),
                label: Text(
                  isSw ? 'Ongeza Njia Nyingine (Split)' : 'Add Another Payment',
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildExchangeRateField({
    required BuildContext context,
    required bool isSw,
    required Color textPrimary,
    required Color textSecondary,
  }) {
    final loc = context.loc;
    final sourceLabel = switch (_rateSource) {
      'live' => isSw ? 'Kiwango cha sasa' : 'Live rate',
      'cache' => isSw ? 'Kimehifadhiwa' : 'Cached rate',
      'remembered' => isSw ? 'Kilichotumika mwisho' : 'Last used',
      'manual' => isSw ? 'Kimewekwa nawe' : 'Custom rate',
      'fallback' => isSw ? 'Kiwango cha msingi' : 'Offline baseline',
      _ => '',
    };

    return TextField(
      controller: _exchangeRateController,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      style: TextStyle(color: textPrimary, fontWeight: FontWeight.w600),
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
                tooltip:
                    isSw ? 'Vuta kiwango cha sasa' : 'Fetch live market rate',
                onPressed: () =>
                    _onCurrencySelected(_currency, preferMarketRate: true),
              ),
      ),
    );
  }

  Widget _buildBottomActionBar({
    required BuildContext context,
    required bool isSw,
    required bool isDark,
    required Color cardBg,
    required Color borderColor,
    required Color textPrimary,
    required Color textSecondary,
  }) {
    String nextLabel;
    if (_step == 0) {
      nextLabel = isSw ? 'Endelea: Bidhaa →' : 'Next: Add Items →';
    } else if (_step == 1) {
      final totalStr = formatMoney(_totalAmount, symbol: _currency);
      nextLabel = _hasValidItems
          ? (isSw ? 'Endelea ($totalStr) →' : 'Next: Check ($totalStr) →')
          : (isSw ? 'Andika angalau bidhaa 1' : 'Add at least 1 item name');
    } else {
      final totalStr = formatMoney(_totalAmount, symbol: _currency);
      nextLabel = isSw
          ? 'Tengeneza Ankara ($totalStr)'
          : 'Create & Preview ($totalStr)';
    }

    return Container(
      decoration: BoxDecoration(
        color: cardBg,
        border: Border(top: BorderSide(color: borderColor)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.25 : 0.05),
            blurRadius: 8,
            offset: const Offset(0, -2),
          ),
        ],
      ),
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
          child: Row(
            children: [
              if (_step == 0)
                Expanded(
                  child: Text(
                    _hasBuyer
                        ? '✓ ${_customerNameController.text.trim()}'
                        : (isSw
                            ? 'Andika jina la mteja kwanza'
                            : 'Enter buyer name to continue'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: _hasBuyer ? AppColors.success : textSecondary,
                    ),
                  ),
                )
              else
                OutlinedButton(
                  onPressed: _saving ? null : () => setState(() => _step--),
                  child: Text(isSw ? '← Rudi' : '← Back'),
                ),
              const SizedBox(width: 10),
              Expanded(
                flex: _step == 0 ? 1 : 2,
                child: SizedBox(
                  height: 48,
                  child: FilledButton(
                    onPressed: _step < 2
                        ? (_canContinue ? () => setState(() => _step++) : null)
                        : (_canSave ? _save : null),
                    child: _saving
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : Text(
                            nextLabel,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 14,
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
    final selected = await _showCatalogBottomDrawer();
    if (selected == null || !mounted) return;
    final emptyIdx =
        _lines.indexWhere((l) => l.description.text.trim().isEmpty);
    if (emptyIdx >= 0) {
      await _applyProductToLine(_lines[emptyIdx], selected);
    } else {
      final orgState = ref.read(settingsControllerProvider);
      final vatRate = (orgState is SettingsLoaded &&
              orgState.organization.defaultVatRate > 0)
          ? orgState.organization.defaultVatRate
          : 18.0;
      final added = _LineInputs()
        ..taxRatePercent = _documentTitle == 'TAX INVOICE' ? vatRate : 0;
      setState(() => _lines.add(added));
      await _applyProductToLine(added, selected);
    }
  }

  Future<void> _pickProductForLine(_LineInputs line) async {
    final selected = await _showCatalogBottomDrawer();
    if (selected != null && mounted) {
      await _applyProductToLine(line, selected);
    }
  }

  Future<Product?> _showCatalogBottomDrawer() async {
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
    if (!mounted) return null;

    final updatedState = ref.read(productsControllerProvider);
    final availableProducts =
        updatedState is ProductsLoaded ? updatedState.items : items;
    final availablePrices =
        updatedState is ProductsLoaded ? updatedState.prices : prices;

    final nativePrices = await _loadNativeCurrencyPrices(_currency);
    if (!mounted) return null;

    return showModalBottomSheet<Product>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.resolveCardBackground(context),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetCtx) => _CatalogPickerSheet(
        products: availableProducts,
        prices: availablePrices,
        nativeCurrencyPrices: nativePrices,
        currency: _currency,
        baseCurrency: _baseCurrency,
        exchangeRate: _exchangeRate,
      ),
    );
  }

  Future<void> _applyProductToLine(_LineInputs line, Product selected) async {
    final updatedState = ref.read(productsControllerProvider);
    final availablePrices = updatedState is ProductsLoaded
        ? updatedState.prices
        : const <String, double>{};
    final nativePrices = await _loadNativeCurrencyPrices(_currency);
    if (!mounted) return;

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
            description: line.combinedDescription,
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

  static String _friendlyDocTitle(String title, bool isSw) => switch (title) {
        'TAX INVOICE' =>
          isSw ? 'Ankara ya Kodi (VAT 18%)' : 'Tax Invoice (VAT 18%)',
        'INVOICE' => isSw ? 'Ankara ya Kawaida' : 'Normal Invoice',
        'PROFORMA INVOICE' =>
          isSw ? 'Ankara ya Makadirio (Proforma)' : 'Proforma Invoice',
        'QUOTATION' => isSw ? 'Nukuu ya Bei (Quotation)' : 'Quotation',
        _ => title,
      };

  static String _shortDocTitle(String title, bool isSw) => switch (title) {
        'TAX INVOICE' => isSw ? 'Tax Invoice' : 'Tax Invoice',
        'INVOICE' => isSw ? 'Ankara' : 'Invoice',
        'PROFORMA INVOICE' => 'Proforma',
        'QUOTATION' => 'Quotation',
        _ => title,
      };

  static String _isoDate(DateTime value) =>
      '${value.year}-${value.month.toString().padLeft(2, '0')}-'
      '${value.day.toString().padLeft(2, '0')}';
}

class _FintechStepper extends StatelessWidget {
  const _FintechStepper({
    required this.step,
    required this.isSwahili,
    required this.hasBuyer,
    required this.hasItems,
    required this.onTap,
  });

  final int step;
  final bool isSwahili;
  final bool hasBuyer;
  final bool hasItems;
  final ValueChanged<int> onTap;

  @override
  Widget build(BuildContext context) {
    final labels = isSwahili
        ? const ['1. Mteja', '2. Bidhaa', '3. Malizia']
        : const ['1. Buyer', '2. Items', '3. Finish'];
    final primary = Theme.of(context).colorScheme.primary;
    final secondaryBg = AppColors.resolveSurfaceSecondary(context);
    final textPrimary = AppColors.resolveTextPrimary(context);

    return Row(
      children: [
        for (var i = 0; i < labels.length; i++) ...[
          if (i > 0) const SizedBox(width: 8),
          Expanded(
            child: InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: () => onTap(i),
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
                decoration: BoxDecoration(
                  color: i == step ? primary : secondaryBg,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    if (i < step &&
                        ((i == 0 && hasBuyer) || (i == 1 && hasItems))) ...[
                      const Icon(Icons.check_circle,
                          size: 14, color: AppColors.success),
                      const SizedBox(width: 4),
                    ],
                    Flexible(
                      child: Text(
                        labels[i],
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: i == step ? Colors.white : textPrimary,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class _SellerReadinessBanner extends StatelessWidget {
  const _SellerReadinessBanner({
    required this.isSwahili,
    required this.organization,
    required this.onEdit,
  });

  final bool isSwahili;
  final Organization organization;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) {
    final hasBank = (organization.bankName?.trim().isNotEmpty ?? false) ||
        (organization.mobileMoneyDetails?.trim().isNotEmpty ?? false) ||
        organization.paymentAccounts.isNotEmpty;
    final hasName = organization.name?.trim().isNotEmpty ?? false;
    final ready = hasBank && hasName;
    final name = hasName
        ? organization.name!.trim()
        : (isSwahili ? 'Biashara Yako' : 'Your Business');

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: AppColors.resolveCardBackground(context),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: ready
              ? AppColors.resolveBorder(context)
              : AppColors.warning.withValues(alpha: 0.6),
        ),
      ),
      child: Row(
        children: [
          Icon(
            ready ? Icons.verified_rounded : Icons.warning_amber_rounded,
            size: 20,
            color: ready ? AppColors.success : AppColors.warning,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  ready
                      ? (isSwahili
                          ? 'Taarifa za biashara na benki ziko tayari'
                          : 'Your business info & bank ready')
                      : (isSwahili
                          ? 'Weka benki au Lipa Namba yako'
                          : 'Add your bank or Lipa Namba'),
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: AppColors.resolveTextPrimary(context),
                  ),
                ),
                Text(
                  name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11.5,
                    color: AppColors.resolveTextSecondary(context),
                  ),
                ),
              ],
            ),
          ),
          TextButton(
            onPressed: onEdit,
            child: Text(isSwahili ? 'Hariri' : 'Edit'),
          ),
        ],
      ),
    );
  }
}

class _ChecklistTile extends StatelessWidget {
  const _ChecklistTile({
    required this.isDone,
    required this.title,
    required this.subtitle,
    required this.actionLabel,
    required this.onTap,
    this.isOptional = false,
    this.isWarning = false,
  });

  final bool isDone;
  final bool isOptional;
  final bool isWarning;
  final String title;
  final String subtitle;
  final String actionLabel;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final iconColor = isWarning
        ? AppColors.warning
        : (isDone ? AppColors.success : AppColors.primary);
    final icon = isWarning
        ? Icons.warning_amber_rounded
        : (isDone
            ? Icons.check_circle_rounded
            : (isOptional
                ? Icons.add_circle_outline
                : Icons.radio_button_unchecked));

    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(
          children: [
            Icon(icon, size: 20, color: iconColor),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                      color: AppColors.resolveTextPrimary(context),
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11.5,
                      color: AppColors.resolveTextSecondary(context),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Text(
              actionLabel,
              style: const TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
                color: AppColors.primary,
              ),
            ),
          ],
        ),
      ),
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
  final details = TextEditingController();
  final quantity = TextEditingController(text: '1');
  final unitPrice = TextEditingController();
  final discount = TextEditingController();
  double taxRatePercent = 0;

  String get combinedDescription {
    final title = description.text.trim();
    final sub = details.text.trim();
    return sub.isEmpty ? title : '$title\n$sub';
  }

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
    details.dispose();
    quantity.dispose();
    unitPrice.dispose();
    discount.dispose();
  }
}

class _InitialPaymentEntry {
  _InitialPaymentEntry({
    this.method = 'Bank Transfer',
  })  : amountController = TextEditingController(),
        referenceController = TextEditingController();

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

class _FintechLineCard extends StatelessWidget {
  const _FintechLineCard({
    required this.index,
    required this.inputs,
    required this.currency,
    required this.unitsOfMeasure,
    required this.canRemove,
    required this.isSwahili,
    required this.onChanged,
    required this.onUnitPriceChanged,
    required this.onQuantityDelta,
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
  final ValueChanged<double> onQuantityDelta;
  final VoidCallback onPickCatalog;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textPrimary = AppColors.resolveTextPrimary(context);
    final textSecondary = AppColors.resolveTextSecondary(context);
    final cardBg = AppColors.resolveCardBackground(context);
    final borderColor = AppColors.resolveBorder(context);
    final isCustom = inputs.productId == null;

    return Card(
      elevation: isDark ? 0 : 0.5,
      color: cardBg,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: borderColor),
      ),
      margin: const EdgeInsets.only(bottom: 10),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Container(
                  width: 26,
                  height: 26,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: AppColors.resolveSurfaceSecondary(context),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    '${index + 1}',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      color: textPrimary,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: AppColors.resolveSurfaceSecondary(context),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    isCustom
                        ? (isSwahili ? 'Umeandika mwenyewe' : 'Custom')
                        : (isSwahili ? 'Kwenye Orodha' : 'Saved'),
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: textSecondary,
                    ),
                  ),
                ),
                const Spacer(),
                if (canRemove)
                  TextButton.icon(
                    onPressed: onRemove,
                    style: TextButton.styleFrom(
                      foregroundColor: AppColors.error,
                      visualDensity: VisualDensity.compact,
                    ),
                    icon: const Icon(Icons.close, size: 16),
                    label: Text(isSwahili ? 'Ondoa' : 'Remove'),
                  ),
              ],
            ),
            const SizedBox(height: 10),
            TextField(
              controller: inputs.description,
              onChanged: (_) => onChanged(),
              style: TextStyle(
                color: textPrimary,
                fontSize: 15,
                fontWeight: FontWeight.w600,
              ),
              decoration: InputDecoration(
                labelText: isSwahili
                    ? 'Jina la Bidhaa au Huduma *'
                    : 'Item or Service Name *',
                hintText: isSwahili
                    ? 'mf. Ufundi Bomba, Mchele 50kg, Usafiri...'
                    : 'e.g. Plumbing Repair, Rice 50kg, Delivery...',
                suffixIcon: IconButton(
                  icon: const Icon(Icons.inventory_2_outlined, size: 18),
                  tooltip:
                      isSwahili ? 'Chagua Kwenye Orodha' : 'Pick from Saved',
                  onPressed: onPickCatalog,
                ),
              ),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: inputs.details,
              onChanged: (_) => onChanged(),
              style: TextStyle(
                color: textSecondary,
                fontSize: 13,
              ),
              decoration: InputDecoration(
                isDense: true,
                labelText: isSwahili
                    ? 'Maelezo Mafupi ya Ziada (Si Lazima)'
                    : 'Details / Scope Note (Optional)',
                hintText: isSwahili
                    ? 'mf. Ukaguzi wa kiufundi na ushauri'
                    : 'e.g. Advisory & technical assessment',
              ),
            ),
            const SizedBox(height: 10),
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Expanded(
                  flex: 4,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        isSwahili ? 'Idadi' : 'How many?',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          color: textSecondary,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Container(
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: borderColor),
                        ),
                        child: Row(
                          children: [
                            InkWell(
                              onTap: () => onQuantityDelta(-1),
                              child: const Padding(
                                padding: EdgeInsets.symmetric(
                                    horizontal: 10, vertical: 12),
                                child: Icon(Icons.remove, size: 16),
                              ),
                            ),
                            Expanded(
                              child: TextField(
                                controller: inputs.quantity,
                                textAlign: TextAlign.center,
                                onChanged: (_) => onChanged(),
                                style: TextStyle(
                                  color: textPrimary,
                                  fontWeight: FontWeight.w700,
                                ),
                                keyboardType:
                                    const TextInputType.numberWithOptions(
                                        decimal: true),
                                decoration: const InputDecoration(
                                  border: InputBorder.none,
                                  isDense: true,
                                  contentPadding:
                                      EdgeInsets.symmetric(vertical: 10),
                                ),
                              ),
                            ),
                            InkWell(
                              onTap: () => onQuantityDelta(1),
                              child: const Padding(
                                padding: EdgeInsets.symmetric(
                                    horizontal: 10, vertical: 12),
                                child: Icon(Icons.add, size: 16),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  flex: 3,
                  child: DropdownButtonFormField<String>(
                    initialValue: unitsOfMeasure.contains(inputs.unitOfMeasure)
                        ? inputs.unitOfMeasure
                        : unitsOfMeasure.first,
                    isExpanded: true,
                    dropdownColor: cardBg,
                    style: TextStyle(
                      color: textPrimary,
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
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
                  flex: 4,
                  child: TextField(
                    controller: inputs.unitPrice,
                    onChanged: (_) => onUnitPriceChanged(),
                    textAlign: TextAlign.right,
                    style: TextStyle(
                      color: textPrimary,
                      fontWeight: FontWeight.w700,
                    ),
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    decoration: InputDecoration(
                      labelText: isSwahili
                          ? 'Bei ya 1 ($currency)'
                          : 'Price for 1 ($currency)',
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.only(top: 8),
              decoration: BoxDecoration(
                border: Border(top: BorderSide(color: borderColor)),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    isSwahili ? 'Jumla' : 'Line Total',
                    style: TextStyle(fontSize: 12, color: textSecondary),
                  ),
                  Text(
                    formatMoney(inputs.lineTotal, symbol: currency),
                    style: TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w800,
                      color: textPrimary,
                    ),
                  ),
                ],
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
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: AppColors.resolveBorder(context),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    isSw ? 'Chagua Bidhaa au Huduma' : 'Pick a Saved Product',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      color: textPrimary,
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              TextField(
                autofocus: true,
                style: TextStyle(
                  color: textPrimary,
                  fontWeight: FontWeight.w500,
                ),
                onChanged: (v) =>
                    setState(() => _query = v.trim().toLowerCase()),
                decoration: InputDecoration(
                  hintText:
                      isSw ? 'Tafuta bidhaa...' : 'Search saved products...',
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
                                fontWeight: FontWeight.w700,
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
                                fontWeight: FontWeight.w800,
                                color: AppColors.primary,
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

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.resolveSurfaceSecondary(context),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.resolveBorder(context)),
      ),
      child: Row(
        children: [
          Icon(
            complete ? Icons.verified_outlined : Icons.info_outline,
            color: complete ? AppColors.success : AppColors.warning,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              complete
                  ? (isSwahili
                      ? 'Benki, masharti na sahihi vinatoka kwenye Wasifu wa Kampuni.'
                      : 'Bank, terms and signatory come from your Company Profile.')
                  : (isSwahili
                      ? 'Ongeza benki / Lipa Namba ili ionekane kwenye ankara.'
                      : 'Add bank / mobile money so it shows on invoices.'),
              style: TextStyle(
                fontSize: 12,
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
    );
  }
}
