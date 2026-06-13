"""SQLAlchemy model for the operator_haberleri table."""
from datetime import datetime
from sqlalchemy import Column, Integer, String, DateTime, Boolean, Sequence
from sqlalchemy.orm import declarative_base

HaberBase = declarative_base()


class OperatorHaberleri(HaberBase):
    __tablename__ = "operator_haberleri"

    id = Column(Integer, Sequence("operator_haberleri_id_seq"), primary_key=True)
    operator_adi = Column(String(50), nullable=True)
    haber_basligi = Column(String(255), nullable=True)
    haber_basligi_tr = Column(String(255), nullable=True)
    ozet_metin = Column(String(1000), nullable=True)
    gorsel_url = Column(String(2000), nullable=True)
    kaynak_link = Column(String(2000), unique=True, nullable=False)
    yayin_tarihi = Column(DateTime, default=datetime.utcnow)
    haber_durumu = Column(Boolean, default=True)
    orijinal_dil = Column(String(10), nullable=False, server_default="tr")
    kategori = Column(String(100), nullable=False, server_default="Genel")
    global_kaynak = Column(Boolean, nullable=False, server_default="false")
    # OpenAI ile çeviri/özet (True); kural tabanlı / sumy fallback (False)
    ozet_ai = Column(Boolean, nullable=False, server_default="false")

    def to_dict(self) -> dict:
        return {
            "id": self.id,
            "operator_adi": self.operator_adi,
            "haber_basligi": self.haber_basligi,
            "haber_basligi_tr": self.haber_basligi_tr,
            "ozet_metin": self.ozet_metin,
            "gorsel_url": self.gorsel_url,
            "kaynak_link": self.kaynak_link,
            "yayin_tarihi": self.yayin_tarihi.isoformat() if self.yayin_tarihi else None,
            "haber_durumu": self.haber_durumu,
            "orijinal_dil": self.orijinal_dil,
            "kategori": self.kategori,
            "global_kaynak": self.global_kaynak,
            "ozet_ai": self.ozet_ai,
        }
