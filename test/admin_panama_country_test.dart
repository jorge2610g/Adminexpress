import 'package:adminexpress/admin_document_read_section.dart';
import 'package:adminexpress/admin_driver_document_requirements.dart';
import 'package:adminexpress/core/admin_money.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('el desplegable de país siempre contiene el valor elegido', () {
    expect(documentRequirementCountries(null, null), ['BO', 'CL', 'PA']);
    expect(documentRequirementCountries('PA', 'PA'), ['PA']);
    expect(documentRequirementCountries('CL', null), ['CL']);
    expect(documentRequirementCountries('PE', 'PE'), ['PE']);
    expect(documentRequirementCountries(null, 'PE'), ['BO', 'CL', 'PA', 'PE']);
    expect(documentRequirementCountries('PA', 'BO'), ['PA', 'BO']);
  });

  test('nombre y moneda de la ciudad', () {
    expect(adminCountryName('pa'), 'Panamá');
    expect(adminCountryName('PE'), 'PE');
    expect(documentReadCountryText('PA'), 'Panamá');
    expect(adminCountryCurrency('PA'), 'USD');
    expect(adminCountryCurrency('BO'), 'BOB');
    expect(adminCountryCurrency('CL'), 'CLP');
    expect(adminCountryCurrency(null), 'CLP');
  });
}
