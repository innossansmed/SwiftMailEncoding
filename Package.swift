// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "SwiftMailEncoding",
    platforms: [
        .iOS(.v15),
        .macOS(.v12)
    ],
    products: [
        .library(name: "SwiftMailEncoding", targets: ["SwiftMailEncoding"])
    ],
    targets: [
        .target(
            name: "Cuchardet",
            path: "Sources/Cuchardet",
            sources: [
                "src/CharDistribution.cpp",
                "src/JpCntx.cpp",
                "src/LangModels/LangArabicModel.cpp",
                "src/LangModels/LangBelarusianModel.cpp",
                "src/LangModels/LangBulgarianModel.cpp",
                "src/LangModels/LangCatalanModel.cpp",
                "src/LangModels/LangCroatianModel.cpp",
                "src/LangModels/LangCzechModel.cpp",
                "src/LangModels/LangDanishModel.cpp",
                "src/LangModels/LangEnglishModel.cpp",
                "src/LangModels/LangEsperantoModel.cpp",
                "src/LangModels/LangEstonianModel.cpp",
                "src/LangModels/LangFinnishModel.cpp",
                "src/LangModels/LangFrenchModel.cpp",
                "src/LangModels/LangGeorgianModel.cpp",
                "src/LangModels/LangGermanModel.cpp",
                "src/LangModels/LangGreekModel.cpp",
                "src/LangModels/LangHebrewModel.cpp",
                "src/LangModels/LangHindiModel.cpp",
                "src/LangModels/LangHungarianModel.cpp",
                "src/LangModels/LangIrishModel.cpp",
                "src/LangModels/LangItalianModel.cpp",
                "src/LangModels/LangLatvianModel.cpp",
                "src/LangModels/LangLithuanianModel.cpp",
                "src/LangModels/LangMacedonianModel.cpp",
                "src/LangModels/LangMalteseModel.cpp",
                "src/LangModels/LangNorwegianModel.cpp",
                "src/LangModels/LangPolishModel.cpp",
                "src/LangModels/LangPortugueseModel.cpp",
                "src/LangModels/LangRomanianModel.cpp",
                "src/LangModels/LangRussianModel.cpp",
                "src/LangModels/LangSerbianModel.cpp",
                "src/LangModels/LangSlovakModel.cpp",
                "src/LangModels/LangSloveneModel.cpp",
                "src/LangModels/LangSpanishModel.cpp",
                "src/LangModels/LangSwedishModel.cpp",
                "src/LangModels/LangThaiModel.cpp",
                "src/LangModels/LangTurkishModel.cpp",
                "src/LangModels/LangUkrainianModel.cpp",
                "src/LangModels/LangVietnameseModel.cpp",
                "src/nsBig5Prober.cpp",
                "src/nsCharSetProber.cpp",
                "src/nsCJKDetector.cpp",
                "src/nsEscCharsetProber.cpp",
                "src/nsEscSM.cpp",
                "src/nsEUCJPProber.cpp",
                "src/nsEUCKRProber.cpp",
                "src/nsEUCTWProber.cpp",
                "src/nsGB2312Prober.cpp",
                "src/nsHebrewProber.cpp",
                "src/nsJohabProber.cpp",
                "src/nsLanguageDetector.cpp",
                "src/nsLatin1Prober.cpp",
                "src/nsMBCSGroupProber.cpp",
                "src/nsMBCSSM.cpp",
                "src/nsSBCharSetProber.cpp",
                "src/nsSBCSGroupProber.cpp",
                "src/nsSJISProber.cpp",
                "src/nsUniversalDetector.cpp",
                "src/nsUTF8Prober.cpp",
                "src/uchardet.cpp"
            ],
            publicHeadersPath: "include",
            cxxSettings: [
                .headerSearchPath("src"),
                .define("VERSION", to: "\"0.0.8\"")
            ]
        ),
        .target(
            name: "SwiftMailEncoding",
            dependencies: ["Cuchardet"],
            path: "Sources/SwiftMailEncoding"
        ),
        .testTarget(
            name: "SwiftMailEncodingTests",
            dependencies: ["SwiftMailEncoding"],
            path: "Tests",
            resources: [
                .copy("TestData")
            ]
        )
    ],
    cxxLanguageStandard: .cxx11
)
