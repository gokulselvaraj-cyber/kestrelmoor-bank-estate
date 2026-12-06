from pathlib import Path

from jinja2 import Environment, FileSystemLoader, select_autoescape
from weasyprint import HTML

from .customers import MailingAddress
from .ledger_extract import AccountStatement
from .merchants import label_for
from .money import fmt_gbp

TEMPLATES = Path(__file__).resolve().parent.parent / "templates"


class Renderer:
    def __init__(self, template_name: str, categories: dict[str, str]):
        env = Environment(loader=FileSystemLoader(TEMPLATES), autoescape=select_autoescape(["html", "j2"]))
        env.filters["gbp"] = fmt_gbp
        self.template = env.get_template(template_name)
        self.categories = categories

    def html(self, stmt: AccountStatement, address: MailingAddress) -> str:
        rows = [
            {"date": t.posted, "description": t.description, "category": label_for(self.categories, t.mcc),
             "amount": t.amount, "balance": t.balance}
            for t in stmt.transactions
        ]
        return self.template.render(stmt=stmt, address=address, rows=rows)

    def pdf(self, stmt: AccountStatement, address: MailingAddress) -> tuple[bytes, int]:
        doc = HTML(string=self.html(stmt, address)).render()
        return doc.write_pdf(), len(doc.pages)
