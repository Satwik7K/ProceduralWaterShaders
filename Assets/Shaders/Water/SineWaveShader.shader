Shader "Water/SineWave"
{
    Properties
    {
        _TroughColor    ("Trough Color", Color) = (0.04, 0.12, 0.25, 1)
        _CrestColor     ("Crest Color", Color) = (0.55, 0.85, 1.0, 1)
        _Amplitude      ("Amplitude", Range(0, 2)) = 0.5
        _Wavelength     ("Wavelength", Range(0.5, 20)) = 6
        _Speed          ("Speed", Range(0, 5)) = 1
        _DirectionAngle ("Direction (degrees)", Range(0, 360)) = 0
    }

    SubShader
    {
        Tags { "RenderType"="Opaque" "RenderPipeline"="UniversalPipeline" }

        Pass
        {
            Tags { "LightMode"="UniversalForward" }

            HLSLPROGRAM
            #pragma vertex vert
            #pragma fragment frag
            #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Core.hlsl"

            CBUFFER_START(UnityPerMaterial)
                half4 _TroughColor;
                half4 _CrestColor;
                float _Amplitude;
                float _Wavelength;
                float _Speed;
                float _DirectionAngle;
            CBUFFER_END

            struct Attributes
            {
                float4 positionOS : POSITION;
            };

            struct Varyings
            {
                float4 positionHCS : SV_POSITION;
                float  wave01      : TEXCOORD0;   // sin(phase) remapped from -1..1 to 0..1, for colouring
            };

            Varyings vert(Attributes IN)
            {
                Varyings OUT;

                float3 positionWS = TransformObjectToWorld(IN.positionOS.xyz);

                float k = TWO_PI / _Wavelength;

                float angle = radians(_DirectionAngle);
                float2 D = float2(cos(angle), sin(angle));

                float omega = _Speed * k;

                float phase = k * dot(D, positionWS.xz) - omega * _Time.y;

                float s = sin(phase);
                positionWS.y += _Amplitude * s;

                OUT.positionHCS = TransformWorldToHClip(positionWS);
                OUT.wave01 = s * 0.5 + 0.5;
                return OUT;
            }

            half4 frag(Varyings IN) : SV_Target
            {
                return lerp(_TroughColor, _CrestColor, IN.wave01);
            }
            ENDHLSL
        }
    }
}