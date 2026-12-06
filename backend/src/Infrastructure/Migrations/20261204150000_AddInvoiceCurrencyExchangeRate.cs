using Microsoft.EntityFrameworkCore.Migrations;

#nullable disable

namespace BusinessOS.Infrastructure.Migrations
{
    /// <inheritdoc />
    public partial class AddInvoiceCurrencyExchangeRate : Migration
    {
        /// <inheritdoc />
        protected override void Up(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.AddColumn<string>(
                name: "BaseCurrency",
                schema: "public",
                table: "CustomerInvoices",
                type: "character varying(3)",
                maxLength: 3,
                nullable: false,
                defaultValue: "TZS");

            migrationBuilder.AddColumn<decimal>(
                name: "BaseTotalAmount",
                schema: "public",
                table: "CustomerInvoices",
                type: "decimal(18,2)",
                nullable: false,
                defaultValue: 0m);

            migrationBuilder.AddColumn<decimal>(
                name: "ExchangeRate",
                schema: "public",
                table: "CustomerInvoices",
                type: "decimal(18,6)",
                nullable: false,
                defaultValue: 1m);

            // Backfill BaseCurrency and BaseTotalAmount for existing single-currency invoices
            migrationBuilder.Sql(
                """
                UPDATE public."CustomerInvoices"
                SET "BaseCurrency" = "Currency",
                    "BaseTotalAmount" = "TotalAmount"
                WHERE "BaseTotalAmount" = 0 AND "TotalAmount" <> 0;
                """);
        }

        /// <inheritdoc />
        protected override void Down(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.DropColumn(
                name: "BaseCurrency",
                schema: "public",
                table: "CustomerInvoices");

            migrationBuilder.DropColumn(
                name: "BaseTotalAmount",
                schema: "public",
                table: "CustomerInvoices");

            migrationBuilder.DropColumn(
                name: "ExchangeRate",
                schema: "public",
                table: "CustomerInvoices");
        }
    }
}
