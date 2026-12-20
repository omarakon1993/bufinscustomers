using System.Collections.Generic;

namespace bufinscustomers.Models
{
    /// <summary>
    /// Filtros del Informe de cajas (Churido &amp; Ucrania). Lee de dbo.Ini_Cajas_Churido (hoja de cargue personalizada
    /// Z_Cajas_Churido): una fila por empresa / tipo de caja / año / mes.
    /// </summary>
    public class FiltrosCajas
    {
        /// <summary>Secciones visibles en pantalla que se incluyen en Excel y correo (ids separados por coma; vacío = todas). Ver SeccionesInforme.</summary>
        public string Secciones { get; set; }

        /// <summary>Empresa del informe. Con <see cref="Consolidado"/> se ignora y se usan todas las del informe a las que el usuario tiene acceso.</summary>
        public int IdEmpresa { get; set; }
        /// <summary>Suma las empresas del informe (Churido + Ucrania) y habilita el comparativo por empresa.</summary>
        public bool Consolidado { get; set; }
        public byte IdEscenario { get; set; } = 1;
        /// <summary>Rango continuo de MESES: desde AnioDesde/MesDesde hasta AnioHasta/MesHasta, ambos inclusive.</summary>
        public int AnioDesde { get; set; }
        public int MesDesde { get; set; } = 1;
        public int AnioHasta { get; set; }
        public int MesHasta { get; set; } = 12;
        /// <summary>"Anio" (default) | "Semestre" | "Mes".</summary>
        public string Agrupar { get; set; } = "Anio";
        /// <summary>"USD" (default) | "COP": moneda de precios e ingresos que se muestra y exporta.</summary>
        public string Moneda { get; set; } = "USD";
        /// <summary>Tipos de caja a incluir (null/vacío = todos).</summary>
        public List<string> Tipos { get; set; }

        // Paleta del informe (ver TemaInforme): el servidor re-resuelve y valida para Excel y correo; vacío = Bufins.
        public string Tema { get; set; }
        public string TemaP { get; set; }
        public string TemaS { get; set; }
        public string TemaA { get; set; }
    }

    /// <summary>Un mes con datos (eje del slider de rango).</summary>
    public class CjMes
    {
        public int Anio { get; set; }
        public int Mes { get; set; }
    }

    /// <summary>Meses y tipos de caja con datos para una empresa/escenario (alimenta los filtros).</summary>
    public class CjOpciones
    {
        public List<CjMes> Meses { get; set; } = new List<CjMes>();
        public List<string> Tipos { get; set; } = new List<string>();
        public bool HayDatos { get; set; }
    }

    /// <summary>Un periodo del eje X. <c>Sub</c> es 0 para "Anio", 1-2 para "Semestre" y 1-12 para "Mes".</summary>
    public class CjPeriodo
    {
        public int Anio { get; set; }
        public int Sub { get; set; }
    }

    /// <summary>
    /// Medidas de un tipo de caja (o del total) alineadas con <see cref="CjReporte.Periodos"/>.
    /// Precio = ingreso / cajas de 20 kg (PONDERADO por volumen, igual que las hojas «Precio Prom Pond» del Excel de origen).
    /// </summary>
    public class CjSerie
    {
        public string Tipo { get; set; }
        public decimal?[] Cajas20 { get; set; }
        public decimal?[] CajasUnd { get; set; }
        public decimal?[] IngresoCop { get; set; }
        public decimal?[] IngresoUsd { get; set; }
        public decimal?[] PrecioUsd { get; set; }
        public decimal?[] PrecioCop { get; set; }
        /// <summary>TRM promedio del periodo (promedio de las TRM mensuales).</summary>
        public decimal?[] Trm { get; set; }
        /// <summary>Participación del tipo en las cajas de 20 kg del periodo (fracción 0-1). En la serie del total es 1.</summary>
        public decimal?[] Mix { get; set; }
        // Variación contra el mismo periodo del año anterior (fracción: 0,05 = 5 %); null si no hay comparable.
        public decimal?[] VarCajas { get; set; }
        public decimal?[] VarPrecioUsd { get; set; }
        public decimal?[] VarPrecioCop { get; set; }
        public decimal?[] VarIngresoUsd { get; set; }
        public decimal?[] VarIngresoCop { get; set; }
        // Acumulados de todo el rango (columna «Total / Promedio» de las tablas).
        public decimal TotCajas20 { get; set; }
        public decimal TotCajasUnd { get; set; }
        public decimal TotIngresoCop { get; set; }
        public decimal TotIngresoUsd { get; set; }
        public decimal? PromPrecioUsd { get; set; }
        public decimal? PromPrecioCop { get; set; }
        /// <summary>Participación del tipo en todo el rango.</summary>
        public decimal? MixRango { get; set; }
    }

    /// <summary>Un año con sus 12 meses (estacionalidad): cajas de 20 kg y precio ponderado por mes.</summary>
    public class CjAnioMes
    {
        public int Anio { get; set; }
        public decimal?[] Cajas20 { get; set; }
        public decimal?[] PrecioUsd { get; set; }
        public decimal?[] PrecioCop { get; set; }
    }

    /// <summary>Un año con sus dos semestres (índice 0 = S1, 1 = S2).</summary>
    public class CjAnioSem
    {
        public int Anio { get; set; }
        public decimal?[] Cajas20 { get; set; }
        public decimal?[] PrecioUsd { get; set; }
        public decimal?[] PrecioCop { get; set; }
    }

    /// <summary>Medidas de una empresa alineadas con los periodos (solo en el consolidado).</summary>
    public class CjEmpresaSerie
    {
        public int IdEmpresa { get; set; }
        public string Nombre { get; set; }
        public decimal?[] Cajas20 { get; set; }
        public decimal?[] PrecioUsd { get; set; }
        public decimal?[] PrecioCop { get; set; }
        public decimal?[] IngresoUsd { get; set; }
        public decimal?[] IngresoCop { get; set; }
        public decimal TotCajas20 { get; set; }
        public decimal TotIngresoUsd { get; set; }
        public decimal TotIngresoCop { get; set; }
        public decimal? PromPrecioUsd { get; set; }
        public decimal? PromPrecioCop { get; set; }
    }

    /// <summary>Tipo de caja destacado en un KPI (nombre + valor).</summary>
    public class CjDestacado
    {
        public string Tipo { get; set; }
        public decimal Valor { get; set; }
    }

    public class CjReporte
    {
        public bool SinDatos { get; set; }
        public string Agrupar { get; set; }
        public bool Consolidado { get; set; }
        public int AnioDesde { get; set; }
        public int MesDesde { get; set; }
        public int AnioHasta { get; set; }
        public int MesHasta { get; set; }
        public List<CjPeriodo> Periodos { get; set; } = new List<CjPeriodo>();
        public List<CjSerie> Series { get; set; } = new List<CjSerie>();
        public CjSerie Total { get; set; }
        /// <summary>Índice (en Periodos) del último periodo con cajas; -1 si no hay.</summary>
        public int IdxUltimo { get; set; } = -1;
        /// <summary>Tipo con más cajas de 20 kg en todo el rango (Valor = su participación).</summary>
        public CjDestacado TipoLider { get; set; }
        /// <summary>Tipo de mayor precio ponderado del rango (Valor en USD; el COP sale de la serie).</summary>
        public CjDestacado TipoMasCaro { get; set; }
        public List<CjAnioMes> PorMes { get; set; } = new List<CjAnioMes>();
        public List<CjAnioSem> PorSemestre { get; set; } = new List<CjAnioSem>();
        /// <summary>Solo en el consolidado: una serie por empresa.</summary>
        public List<CjEmpresaSerie> Empresas { get; set; } = new List<CjEmpresaSerie>();
        /// <summary>Hay al menos un periodo con comparable del año anterior (si no, las variaciones salen "—").</summary>
        public bool HayComparable { get; set; }
        /// <summary>Meses con dato del último año del rango (&lt; 12 = año parcial: sus totales son provisionales).</summary>
        public int MesesUltimoAnio { get; set; }
        /// <summary>Hay registros con TRM vacía o 0: sus ingresos y precios en USD no se pueden calcular.</summary>
        public bool HayTrmFaltante { get; set; }
    }
}
