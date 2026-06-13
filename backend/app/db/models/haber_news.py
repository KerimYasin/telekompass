from sqlalchemy import Column, Integer, String, Text, Boolean, DateTime
from datetime import datetime

from app.db.haber_db import HaberBase

class HaberNews(HaberBase):
    """
    SQLAlchemy Model strictly matching the 'operator_haberleri' table generated 
    by the independent Haber ETL backend logic. Kept read-only contextually.
    """
    __tablename__ = 'operator_haberleri'

    id = Column(Integer, primary_key=True, autoincrement=True)
    operator_adi = Column(String(50))
    haber_basligi = Column(String(255))
    haber_basligi_tr = Column(String(255), nullable=True)
    ozet_metin = Column(String(1000))
    gorsel_url = Column(String(2000), nullable=True)
    kaynak_link = Column(String(2000), unique=True, nullable=False)
    yayin_tarihi = Column(DateTime, default=datetime.utcnow)
    haber_durumu = Column(Boolean, default=True)
    orijinal_dil = Column(String(10), nullable=False, server_default="tr")
    kategori = Column(String(100), nullable=False, server_default="Genel")
    global_kaynak = Column(Boolean, nullable=False, server_default="false")
    ozet_ai = Column(Boolean, nullable=False, server_default="false")
