using System.Collections.Generic;

namespace bufinscustomers.Models
{
    /// <summary>
    /// Filtros del Informe de cajas (Churido &amp; Ucrania). Lee de dbo.Ini_Cajas_Churido (hoja de cargue
    /// personalizada Z_Cajas_Churido): una fila por empresa / tipo de caja / año / mes.
    /// </summary>
    public class FiltrosCajas
    {
        /// <summary>Secciones visibles en pantalla que se incluyen en Excel y correo (ids separados por coma; vacío = todas). Ver SeccionesInforme.</summary>
        public string Secciones { get; set; }

        public int IdEmpresa { get; set; }
        public byte IdEscenario { get; set; } = 1;
        /// <summary>Rango continuo de MESES: desde AnioDesde/MesDesde hasta AnioHasta/MesHasta, ambos inclusive.</summary>
        public int AnioDesde { get; set; }
        public int MesDesde { get; set; } = 1;
        public int AnioHasta { get; set; }
        public int MesHasta { get; set; } = 12;
        /// <summary>"Anio" (default) | "Semestre" | "Mes".</summary>
        public string Agrupar { get; set; } = "Anio";
        /// <summary>"USD" (default) | "COP": moneda de precios e ingresos.</summary>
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

    /// <summary>
    /// Un periodo del eje X. <c>Sub</c> es 0 para "Anio", 1-2 para Semestre y 1-12 para Mes;
    /// la etiqueta la arma quien la muestra (vista / Excel) para respetar el idioma.
    /// </summary>
    public class CjPeriodo
    {
        public int Anio { get; set; }
        public int Sub { get; set; }
    }

    /// <summary>Cifras de un tipo de caja (o del total), alineadas con <see cref="CjReporte.Periodos"/>. null = sin dato.</summary>
    public class CjSerie
    {
        public string Tipo { get; set; }
        /// <summary>Cajas equivalentes de 20 kg del periodo.</summary>
        public decimal?[] Cajas { get; set; }
        /// <summary>Ingreso del periodo en la moneda elegida.</summary>
        public decimal?[] Ingreso { get; set; }
        /// <summary>Precio promedio por caja de 20 kg (ponderado: ingreso / cajas) en la moneda elegida.</summary>
        public decimal?[] Precio { get; set; }
        /// <summary>Participación del tipo en las cajas del periodo (fracción; en el total siempre 1).</summary>
        public decimal?[] Participacion { get; set; }
        /// <summary>Variación vs. el mismo periodo del año anterior (fracción: 0,05 = 5 %); null si no hay comparable.</summary>
        public decimal?[] VarCajas { get; set; }
        public decimal?[] VarIngreso { get; set; }
        public decimal?[] VarPrecio { get; set; }

        // Totales de todo el rango.
        public decimal TotalCajas { get; set; }
        public decimal TotalIngreso { get; set; }
        public decimal? PrecioPromedio { get; set; }
        public decimal? ParticipacionRango { get; set; }
    }

    /// <summary>Tipo de caja destacado en un KPI (nombre + valor).</summary>
    public class CjDestacado
    {
        public string Tipo { get; set; }
        public decimal Valor { get; set; }
    }

    /// <summary>Acumulado del año (YTD): cajas desde enero hasta el último mes con dato, contra el mismo corte del año anterior.</summary>
    public class CjAcumulado
    {
        public int Anio { get; set; }
        public int MesCorte { get; set; }
        public decimal Cajas { get; set; }
        public decimal? CajasAnioAnterior { get; set; }
        public decimal? Variacion { get; set; }
    }

    /// <summary>Cajas de un año mes a mes (estacionalidad): 12 posiciones, null = sin dato.</summary>
    public class CjAnioMeses
    {
        public int Anio { get; set; }
        public decimal?[] Cajas { get; set; }
    }

    public class CjReporte
    {
        public bool SinDatos { get; set; }
        public string Agrupar { get; set; }
        public string Moneda { get; set; }
        public int AnioDesde { get; set; }
        public int MesDesde { get; set; }
        public int AnioHasta { get; set; }
        public int MesHasta { get; set; }
        public List<CjPeriodo> Periodos { get; set; } = new List<CjPeriodo>();
        public List<CjSerie> Series { get; set; } = new List<CjSerie>();
        /// <summary>Todos los tipos seleccionados juntos.</summary>
        public CjSerie Total { get; set; }
        /// <summary>TRM promedio de cada periodo (COP por USD); null si ese periodo no trae TRM.</summary>
        public decimal?[] Trm { get; set; }

        /// <summary>Índice (en Periodos) del último periodo con dato; -1 si no hay.</summary>
        public int IdxUltimo { get; set; } = -1;
        /// <summary>Tipo con más participación en las cajas del último periodo; Valor = participación (fracción).</summary>
        public CjDestacado TipoLider { get; set; }
        public CjAcumulado Acumulado { get; set; }
        public List<CjAnioMeses> Estacionalidad { get; set; } = new List<CjAnioMeses>();

        /// <summary>Hay al menos un periodo con comparable del año anterior (si no, las variaciones salen "—").</summary>
        public bool HayComparable { get; set; }
        /// <summary>Meses con dato del último año del rango (&lt; 12 = año parcial: el total anual es provisional).</summary>
        public int MesesUltimoAnio { get; set; }
        /// <summary>Hay filas con TRM faltante o 0: en USD quedan fuera del precio y del ingreso.</summary>
        public bool HayFilasSinTrm { get; set; }
    }

    /// <summary>Una fila del detalle mensual por tipo de caja (hoja «Detalle» del Excel): lo cargado más lo derivado (ingreso USD y precios).</summary>
    public class CjDetalle
    {
        public string Tipo { get; set; }
        public int Anio { get; set; }
        public int Mes { get; set; }
        public decimal CajasUnd { get; set; }
        public decimal Cajas20Kg { get; set; }
        public decimal ValorCop { get; set; }
        public decimal? Trm { get; set; }
        public decimal? IngresoUsd { get; set; }
        public decimal? PrecioUsd { get; set; }
        public decimal? PrecioCop { get; set; }
    }
}
