Shader "Water/MultiWave"
{
    Properties
    {
        _TroughColor    ("Trough Color", Color) = (0.04, 0.12, 0.25, 1)
        _CrestColor     ("Crest Color", Color) = (0.55, 0.85, 1.0, 1)
        _AmplitudeScale ("Amplitude Scale", Range(0, 2)) = 1
        _SpeedScale     ("Speed Scale", Range(0, 3)) = 1
        _WaveA ("Wave A (dir deg, amp, length, phase)", Vector) = (0, 0.5, 20, 0)
        _WaveB ("Wave B", Vector) = (25, 0.3, 11, 1.3)
        _WaveC ("Wave C", Vector) = (-35, 0.15, 6, 2.7)
        _WaveD ("Wave D", Vector) = (70, 0.07, 3.1, 4.0)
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
                float  _AmplitudeScale;
                float  _SpeedScale;
                float4 _WaveA;
                float4 _WaveB;
                float4 _WaveC;
                float4 _WaveD;
            CBUFFER_END
            
            // Height of ONE wave at horizontal position p (world xz) and time t.
            // wave = (direction in degrees, amplitude, wavelength, phase offset)
            float WaveHeight(float4 wave, float2 p, float t)
            {
                float2 D = float2(cos(radians(wave.x)), sin(radians(wave.x)));
                float k = TWO_PI / wave.z;
                float omega = sqrt(9.81 * k) * _SpeedScale;
                float phase = k * dot(D, p) - omega * t + wave.w;
                return wave.y * sin(phase);
            }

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

                float h = WaveHeight(_WaveA, positionWS.xz, _Time.y)
                        + WaveHeight(_WaveB, positionWS.xz, _Time.y)
                        + WaveHeight(_WaveC, positionWS.xz, _Time.y)
                        + WaveHeight(_WaveD, positionWS.xz, _Time.y);
                h *= _AmplitudeScale;

                positionWS.y += h;

                float maxHeight = max((_WaveA.y + _WaveB.y + _WaveC.y + _WaveD.y) * _AmplitudeScale, 0.0001);

                OUT.positionHCS = TransformWorldToHClip(positionWS);
                OUT.wave01 = h / maxHeight * 0.5 + 0.5;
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